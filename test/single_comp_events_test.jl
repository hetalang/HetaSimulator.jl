platform = load_platform("$HetaSimulatorDir/test/examples/single_comp_events");
model = platform.models[:nameless];

scn0 = Scenario(model, (0.,4000.); observables=[:a0,:c1])
s0 = sim(scn0; tstops=[100., 100.1])
@test isapprox(s0(100.1, :a0)-s0(100., :a0), 0.0; atol=1e-2)
@test isapprox(s0(100.1, :c1)-s0(100., :c1), 0.0; atol=1e-2)

scn1 = Scenario(model, (0.,4000.); observables=[:a0,:c1], events_active=[:sw=>true, :sw_end=>true], events_save=(true,true))
s1 = sim(scn1)
@test isapprox(s1(100.1, :a0)-s1(100., :a0), 1.0; atol=1e-2)
@test isapprox(s1(100.1, :c1)-s1(100., :c1), 0.0; atol=1e-2)

# Mix species/reaction outputs with discrete and derived parameters (not @Const).
@test :switch in keys(parameters(model).discrete)
@test :Vd in keys(parameters(model).derived)
mixed_outputs = [:a0, :c1, :r_inj, :switch, :Vd]
scn_event = Scenario(model, (0., 101.); observables=mixed_outputs,
    events_active=[:sw=>true, :sw_end=>true], saveat=[100., 100.05, 100.1])
event_result = sim(scn_event)
event_table = DataFrame(event_result)
@test names(event_table) == ["t"; string.(mixed_outputs)]
@test all(==(5.), event_table.Vd)
@test event_result(100.05, [:r_inj, :switch, :Vd]) == [10., 1., 5.]
@test vec(Matrix(event_table[event_table.t .== 100.05, mixed_outputs])) ≈ event_result(100.05)

# The existing SimResult loss path must use pre-event parameter values.
@test event_result(100., :switch) == 0.
@test event_result(100., :r_inj) == 0.
@test event_result(100.1, :r_inj) == 10.
data = DataFrame(t=[100., 100.1], measurement=[0., 10.])
data[!, "prob.mean"] = [:r_inj, :r_inj]
data[!, "prob.sigma"] = [1., 1.]
add_measurements!(scn_event, data)
@test loss(event_result, measurements(scn_event)) ≈ 2log(2pi)
@test estimator([:event=>scn_event], [:dose=>10.])() ≈ 2log(2pi)
sigma_point = HetaSimulator.NormalMeasurementPoint(100.1, 10., :r_inj, :switch, 1.)
@test loss(event_result, [sigma_point]) ≈ log(2pi)
