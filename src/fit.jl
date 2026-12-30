const DEFAULT_FITTING_RELTOL = 1e-6
const DEFAULT_FITTING_ABSTOL = 1e-8

### general interface

"""
    fit(
      target,
      parameters_fitted::AbstractVector{<:Pair{Symbol,<:Real}};
      parameters::Union{Nothing, Vector{P}}=nothing,
      estimate::AbstractVector{Bool}=trues(length(parameters_fitted)),
      alg=DEFAULT_ALG,
      reltol=DEFAULT_FITTING_RELTOL,
      abstol=DEFAULT_FITTING_ABSTOL,
      parallel_type=EnsembleSerial(),
      adtype=AutoForwardDiff(),
      ftol_abs = 0.0,
      ftol_rel = 1e-4,
      fit_alg = NLopt.LN_NELDERMEAD(),
      maxiters = 10000,
      maxtime = nothing,
      lbounds = fill(0.0, length(parameters_fitted)),
      ubounds = fill(Inf, length(parameters_fitted)),
      scale = fill(:lin, length(parameters_fitted)),
      progress::Symbol = :minimal,
      kwargs... 
    ) where {P<:Pair}

  Fit parameters to experimental measurements. Returns `FitResult` containing only estimated parameters.

  Example: `fit([:x=>scn2, :y=>scn3, :z=>scn4], [:k1=>0.1,:k2=>0.2,:k3=>0.3])`

  Arguments:

  - `target` : can be a `Platform`, a vector of scenarios, or a vector of pairs (`Vector{Pair{Symbol,Scenario}}`), matching the accepted types of the `estimator` function.
  - `parameters_fitted` : can be a vector of pairs (`Vector{Pair{Symbol,<:Real}}`) or a `DataFrame` with parameter setup, as accepted by `estimator`.
  - `parameters` : parameters, which overwrite both `HetaODESystem` and `Scenario` parameters. Default is `nothing`
  - `estimate` : Boolean mask in `parameters_fitted` order. Defaults to all `true`; `false` fixes the parameter at its supplied nominal value. At least one entry must be `true`. Names in `parameters` and `parameters_fitted` must not overlap, including fixed entries.
  - `alg` : ODE solver. See SciML docs for details. Default is `AutoTsit5(Rosenbrock23())`
  - `reltol` : relative tolerance. Default is 1e-6
  - `abstol` : absolute tolerance. Default is 1e-8
  - `parallel_type` : parallel setup. See SciML docs for details. Default is no parallelism: EnsembleSerial()
  - `adtype` : automatic differentiation type. See SciML docs for details. Default is `AutoForwardDiff()`
  - `ftol_abs` : absolute tolerance on objective value. See `Optimization.jl` docs for details. Default is `0.0`
  - `ftol_rel` : relative tolerance on objective value. See `Optimization.jl` docs for details. Default is `1e-4`
  - `fit_alg` : fitting algorithm. See `Optimization.jl` docs for details. Default is `NLopt.LN_NELDERMEAD()`
  - `maxiters` : maximum number of objective evaluations. See `Optimization.jl` docs for details. Default is `1e4`
  - `maxtime` : maximum optimization time (in seconds). See `Optimization.jl` docs for details. Default is `nothing`
  - `lbounds` : lower parameters bounds, with one entry per `parameters_fitted` (including fixed entries). See `Optimization.jl` docs for details. Default is `fill(0.0, length(parameters_fitted))`
  - `ubounds` : upper parameters bounds, with one entry per `parameters_fitted` (including fixed entries). See `Optimization.jl` docs for details. Default is `fill(Inf, length(parameters_fitted))`
  - `scale`   : scale of the parameters (supports `:lin, :direct, :log, :log10`) to be used during fitting. Default is `fill(:lin, length(parameters_fitted))`.
                `:direct` value is a synonym of `:lin`. Bounds and scales for fixed entries are ignored.
  - `progress` : progress mode display. One of three values: `:silent`, `:minimal`, `:full`. Default is `:minimal`
  - `kwargs...` : other solver related arguments supported by SciMLBase.solve. See SciML docs for details
"""
function fit(
  target,
  parameters_fitted::AbstractVector{<:Pair{Symbol,<:Real}};
  parameters::Union{Nothing, Vector{P}}=nothing,
  estimate::AbstractVector{Bool}=trues(length(parameters_fitted)),
  alg=DEFAULT_ALG,
  reltol=DEFAULT_FITTING_RELTOL,
  abstol=DEFAULT_FITTING_ABSTOL,
  parallel_type=EnsembleSerial(),
  adtype=AutoForwardDiff(),
  ftol_abs = 0.0,
  ftol_rel = 1e-4,
  fit_alg = NLopt.LN_NELDERMEAD(),
  maxiters = 10000,
  maxtime = nothing,
  lbounds = fill(0.0, length(parameters_fitted)),
  ubounds = fill(Inf, length(parameters_fitted)),
  scale = fill(:lin, length(parameters_fitted)),
  progress::Symbol = :minimal,
  kwargs... # other arguments to sim
) where {P<:Pair}

  optprob = generate_optimization_problem(
    target,
    parameters_fitted;
    parameters=parameters,
    estimate=estimate,
    alg=alg,
    reltol=reltol,
    abstol=abstol,
    parallel_type=parallel_type,
    adtype=adtype,
    lbounds=lbounds,
    ubounds=ubounds,
    scale=scale,
    kwargs... # other arguments to sim
  )

  parameters_fitted = parameters_fitted[estimate]
  scale = scale[estimate]
  parameters_names = first.(parameters_fitted)
  prog = ProgressUnknown(; desc ="Fit counter:", spinner=false, enabled=progress!=:silent, showspeed=true)
  numiters = 0
  estim_best = Inf
  function counter_callback(state, estim_obj)
    numiters +=1

    x_unscaled = unscale_params.(state.u, scale)
    if !isnothing(estim_obj) && !isa(estim_obj, ForwardDiff.Dual) && (estim_obj < estim_best)
      estim_best = estim_obj
    end

    values_to_display = [(:ESTIMATOR_BEST, round(estim_best; digits=2))]
    if progress == :full && !(eltype(x_unscaled) <: ForwardDiff.Dual)
      for i in eachindex(x_unscaled)
        push!(values_to_display, (parameters_names[i], round(x_unscaled[i], sigdigits=3)))
      end
    end

    ProgressMeter.update!(prog, numiters, spinner="⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏"; showvalues = values_to_display)

    return false
  end

  optsol = solve(optprob, fit_alg; 
    reltol=ftol_rel, 
    abstol=ftol_abs, 
    maxiters=maxiters, 
    maxtime=maxtime,
    callback=counter_callback)

  minx = optsol.u
  minf = optsol.objective
  ret = Symbol(optsol.retcode)

  # to create pairs from Float64
  parameter_names = _extract_parameter_names(parameters_fitted)
  minx_pairs = [key=>value for (key, value) in zip(parameter_names, unscale_params.(minx, scale))]
  minx_scaled_pairs = [key=>value for (key, value) in zip(parameter_names, minx)]

  return FitResult(minf, minx_pairs, minx_scaled_pairs, ret, numiters)
end

function fit(
  target,
  parameters_fitted::DataFrame;
  parameters::Union{Nothing, Vector{P}}=nothing,
  estimate::AbstractVector{Bool}=Bool.(parameters_fitted.estimate),
  kwargs...
) where {P<:Pair}
  _check_table_fitting_kwargs(kwargs)
  params = parameters_fitted.parameter .=> parameters_fitted.nominal
  fit(target, params; lbounds=parameters_fitted.lower, ubounds=parameters_fitted.upper,
    scale=parameters_fitted.scale, parameters, estimate, kwargs...)
end


function _extract_parameter_names(params::AbstractVector{<:Pair{Symbol,<:Real}})
  return first.(params)
end

function _extract_parameter_names(params::DataFrame)
  gdf = groupby(params, :estimate)
  @assert haskey(gdf, (true,)) "No parameters to estimate."

  return gdf[(true,)].parameter
end
