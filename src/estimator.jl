# likelihood estimator generator

# aux function to allow user write both `Pair{Symbol,Float64}` and `Pair{Symbol,Real}`
# convert to regular `Vector{Pair{Symbol,Float64}}` for further processing
normalize_params(v::AbstractVector{<:Pair{Symbol,<:Real}}) =
    [k => float(val) for (k,val) in v]

_convert_namedtuple_values(::Type{T}, nt::NamedTuple) where {T} =
  NamedTuple{keys(nt)}(T.(Tuple(nt)))

function _validate_estimate(parameters_fitted, parameters, estimate)
  length(estimate) == length(parameters_fitted) ||
    throw(ArgumentError("estimate must have the same length as parameters_fitted."))
  any(estimate) || throw(ArgumentError("No parameters to estimate."))
  names = first.(parameters_fitted)
  isnothing(parameters) || append!(names, first.(parameters))
  allunique(names) || throw(ArgumentError(
    "Parameter names must be unique within and across parameters_fitted and parameters."))
  return nothing
end

function _check_table_fitting_kwargs(kwargs)
  for name in (:scale, :lbounds, :ubounds)
    haskey(kwargs, name) && throw(ArgumentError(
      "$name cannot be passed as a keyword with a parameters DataFrame; configure the table's scale, lower, and upper columns instead."))
  end
  return nothing
end

"""
    function estimator(
      scenario_pairs::AbstractVector{Pair{Symbol, C}},
      parameters_fitted::AbstractVector{<:Pair{Symbol,<:Real}};
      parameters::Union{Nothing, Vector{P}}=nothing,
      estimate::AbstractVector{Bool}=trues(length(parameters_fitted)),
      alg=DEFAULT_ALG,
      reltol=DEFAULT_FITTING_RELTOL,
      abstol=DEFAULT_FITTING_ABSTOL,
      parallel_type=EnsembleSerial(),
      kwargs... # other arguments to sim
    ) where {C<:AbstractScenario, P<:Pair}

  Generates likelihood estimator function for parameter identification and analysis.
  It corresponds to `-2ln(L)` as a function depending on parameter set.

  Example: `estimator([:x=>scn2, :y=>scn3, :z=>scn4], [:k1=>0.1,:k2=>0.2,:k3=>0.3])`

  Arguments:

  - `scenario_pairs` : vector of pairs containing names and scenarios of type [`Scenario`](@ref)
  - `parameters_fitted` : parameters and their nominal values that will be used as default
  - `parameters` : paramters, which overwrite both `Model` and `Scenario` parameters. Default is `nothing`
  - `estimate` : Boolean mask in `parameters_fitted` order. Defaults to all `true`; `false` fixes the parameter at its supplied nominal value. At least one entry must be `true`. Names in `parameters` and `parameters_fitted` must not overlap, including fixed entries.
  - `alg` : ODE solver. See SciML docs for details. Default is AutoTsit5(Rosenbrock23())
  - `reltol` : relative tolerance. Default is 1e-6
  - `abstol` : relative tolerance. Default is 1e-8
  - `parallel_type` : parallel setup. See SciML docs for details. Default is no parallelism: EnsembleSerial()
  - `kwargs...` : other ODE solver related arguments supported by `SciMLBase.solve`. See SciML docs for details

  Returns:

    function(x=last.(parameters_fitted[estimate]))
  
  The method returns anonimous function which depends on estimated parameters only, in their order in `parameters_fitted`.
  This function is ready to be passed to optimizer routine or identifiability analysis.
"""
function estimator(
  scenario_pairs::AbstractVector{Pair{Symbol, C}},
  parameters_fitted::AbstractVector{<:Pair{Symbol,<:Real}};
  parameters::Union{Nothing, Vector{P}}=nothing,
  estimate::AbstractVector{Bool}=trues(length(parameters_fitted)),
  #parameters::Vector{Pair{Symbol, Float64}}=Pair{Symbol, Float64}[],
  alg=DEFAULT_ALG,
  reltol=DEFAULT_FITTING_RELTOL,
  abstol=DEFAULT_FITTING_ABSTOL,
  parallel_type=EnsembleSerial(),
  kwargs... # other arguments to sim
) where {C<:AbstractScenario,P<:Pair}

  _validate_estimate(parameters_fitted, parameters, estimate)
  parameters_fitted_norm = normalize_params(parameters_fitted[estimate])
  parameters_norm = isnothing(parameters) ? Pair{Symbol,Float64}[] : normalize_params(parameters)
  parameters_norm = vcat(parameters_norm, normalize_params(parameters_fitted[.!estimate]))
  fixed_parameters = NamedTuple(parameters_norm)

  # names of parameters used in fitting and saved in parameters field of solution
  parameters_fitted_names = first.(parameters_fitted_norm)

  selected_scenario_pairs = Pair{Symbol,Scenario}[]
  for scenario_pair in scenario_pairs # iterate through scenarios names
    if isempty(last(scenario_pair).measurements)
      @info "Scenario \":$(first(scenario_pair))\" has no measurements. It will be excluded from estimator."
    else
      push!(selected_scenario_pairs, scenario_pair)
    end
  end
  
  isempty(selected_scenario_pairs) && throw("No measurements points included in scenarios.")
  
  # update saveat and initial values
  selected_prob = []
  for scen_pair in selected_scenario_pairs
    scen = last(scen_pair)
    prob_i = !isempty(parameters_norm) ? remake_prob(scen, fixed_parameters; safetycopy=true) : deepcopy(scen.prob)
    prob_i = remake_saveat(prob_i, scen.measurements)
    #=
    prob_i = if !isnothing(parameters)
      params_total_i = merge_strict(scen.parameters, NamedTuple(parameters))
      u0, p0 = scen.init_func(params_total_i)
      remake(prob_i; u0=u0, p=p0)
    else
      prob_i
    end
    =#
    push!(selected_prob, prob_i)
  end

  function prob_func(x) # x::
    function(prob, ctx) # internal_prob_func
      i = ctx.sim_id
      #update_init_values(selected_prob[i], last(selected_scenario_pairs[i]).init_func, x)
      scn = last(selected_scenario_pairs[i])
      T = eltype(x)
      base_parameters = (T <: ForwardDiff.Dual) ? _convert_namedtuple_values(T, scn.parameters) : scn.parameters
      fixed_parameters_i = (T <: ForwardDiff.Dual) ? _convert_namedtuple_values(T, fixed_parameters) : fixed_parameters
      params_total = merge_strict(merge_strict(base_parameters, fixed_parameters_i), x)
      remake_prob(selected_prob[i], scn.init_func, params_total; safetycopy=true) #?safetycopy=false
    end
  end

  function output_func(x)
    function(sol, ctx)
      i = ctx.sim_id
      if !SciMLBase.successful_retcode(sol.retcode)
        @warn "Simulated scenario $i returned $(sol.retcode) status"
        return (Inf, false)
      end
      sv = sol.prob.kwargs[:callback].discrete_callbacks[1].affect!.saved_values
      simulation = Simulation(sv, merge(fixed_parameters, NamedTuple{Tuple(parameters_fitted_names)}(x)), sol.retcode)
      result = SimResult(simulation, last(selected_scenario_pairs[i]))
      loss_val = loss(result, result.scenario.measurements)
      (loss_val, false)
    end
  end

  function _reduction(u, batch, I)
    (sum(batch),false)
  end

  prob(x) = EnsembleProblem(
    EMPTY_PROBLEM;
    prob_func = prob_func(x),
    output_func = output_func(x),
    reduction = _reduction,
    safetycopy=false
  )

  ### function ready for fitting

  function out(x=last.(parameters_fitted_norm))
    x_nt = NamedTuple{Tuple(parameters_fitted_names)}(x)
    solution = solve(
      prob(x_nt),
      alg,
      parallel_type;
      trajectories = length(selected_scenario_pairs),
      reltol,
      abstol,
      save_start = false, 
      save_end = false, 
      save_everystep = false, 
      kwargs...
    )

    return solution.u
  end
  
  return out
end

"""
    function estimator(
      scenario_pairs::AbstractVector{Pair{Symbol, C}},
      parameters_fitted::DataFrame;
      kwargs...
    ) where C<:AbstractScenario

  Generates likelihood estimator function for parameter identification and analysis. 
  It is the interface for parameters from `DataFrame`.
  See more detailes in base `estimator` method.

  Arguments:

  - `scenario_pairs` : vector of pairs containing names and scenarios of type [`Scenario`](@ref)
  - `parameters_fitted` : DataFrame with optimization parameters setup and their initial values, see [`read_parameters`](@ref)
  - `parameters` : additional fixed parameters, with names distinct from all table rows. Default is `nothing`.
  - `scale`, `lbounds`, `ubounds` : not accepted as keywords with a DataFrame. Estimator uses unscaled values and does not apply bounds or scales.
  - `kwargs...` : other arguments supported by `estimator`, see base method.
"""
function estimator(
  scenario_pairs::AbstractVector{Pair{Symbol, C}},
  parameters_fitted::DataFrame;
  parameters::Union{Nothing, Vector{P}}=nothing,
  estimate::AbstractVector{Bool}=Bool.(parameters_fitted.estimate),
  kwargs...
) where {C<:AbstractScenario, P<:Pair}
  _check_table_fitting_kwargs(kwargs)
  params = parameters_fitted.parameter .=> parameters_fitted.nominal
  estimator(scenario_pairs, params; parameters, estimate, kwargs...)
end

"""
    function estimator(
      scenarios::AbstractVector{C},
      parameters_fitted;
      kwargs...
    ) where {C<:AbstractScenario}

  Generates likelihood estimator function for parameter identification and analysis. 
  It is the interface for scenarios in vector.
  See more detailes in base `estimator` method.
    
  Arguments:
  
  - `scenarios` : vector of scenarios of type [`Scenario`](@ref)
  - `parameters_fitted` : optimization parameters and their initial values
  - `kwargs...` : other arguments supported by `estimator`, see base method.
"""
function estimator(
  scenarios::AbstractVector{C},
  parameters_fitted; # DataFrame or Vector{Pair{Symbol,Float64}}
  kwargs...
) where {C<:AbstractScenario}
  scenario_pairs = Pair{Symbol,AbstractScenario}[Symbol("_$i") => scn for (i, scn) in pairs(scenarios)]
  return estimator(scenario_pairs, parameters_fitted; kwargs...)
end

"""
    function estimator(
      platform::Platform,
      parameters_fitted;
      scenarios::Union{AbstractVector{Symbol}, Nothing} = nothing, # all if nothing
      kwargs... 
    )
  
  Generates likelihood estimator function for parameter identification and analysis. 
  It is the interface for Platform.
  See more detailes in base `estimator` method.

  Arguments:

  - `platform` : platform of [`Platform`](@ref) type
  - `parameters_fitted` : optimization parameters and their initial values
  - `scenarios` : vector of scenarios identifiers of type `Symbol`. Default is `nothing`
  - `kwargs...` : other arguments supported by `estimator`, see base method.
"""
function estimator(
  platform::Platform,
  parameters_fitted;
  scenarios::Union{AbstractVector{Symbol}, Nothing} = nothing, # all if nothing
  kwargs... 
)
  if isnothing(scenarios)
    scenario_pairs = [platform.scenarios...]
  else
    scenario_pairs = Pair{Symbol,AbstractScenario}[]
    for scn_name in scenarios
      @assert haskey(platform.scenarios, scn_name) "No scenario :$scn_name found in the platform."
      push!(scenario_pairs, scn_name=>platform.scenarios[scn_name])
    end
  end

  return estimator(scenario_pairs, parameters_fitted; kwargs...)
end

