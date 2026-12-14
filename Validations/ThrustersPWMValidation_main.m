clc
clear all
init

mdl = 'ThrustersPWMValidation';
load_system(mdl);

simIn = Simulink.SimulationInput(mdl);
simIn = simIn.setModelParameter( ...
    'Solver', 'ode5', ...
    'SolverType', 'Fixed-step', ...
    'FixedStep', num2str(dt_step), ...
    'StopTime', num2str(20) ...
    );

out = sim(simIn);

t = out.tout;