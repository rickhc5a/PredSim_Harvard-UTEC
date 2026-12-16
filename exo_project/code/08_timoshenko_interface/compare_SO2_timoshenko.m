%% compare_SO2_timoshenko.m - Compares D and E with SO2 (cost and cuff loads).
% Compara SO2 (ankleExoZhang2017, baselines\with_exo_on v1) contra las
% corridas de run_SO2_timoshenko.m: costo metabolico y R.orthosis.separate
% (tau_human_ST, F_normal_cuff, F_shear_cuff, equilibrium_residual).

root = 'C:\PredSim\exo_project\PredSimResults';
files = { ...
  'SO2 (Zhang ideal)',   fullfile(root,'test_sebastian_k','baselines','with_exo_on','Falisse_et_al_2022_exo_v1.mat');
  'Timo dx0 dy0',        fullfile(root,'timoshenko_SO2','dx0_dy0','Falisse_et_al_2022_exo_v1.mat');
  'Timo dx20 dy10 mm',   fullfile(root,'timoshenko_SO2','dx20mm_dy10mm','Falisse_et_al_2022_exo_v1.mat')};
fld = {'tau_motor','tau_human_ST','F_normal_cuff','F_shear_cuff','equilibrium_residual'};

R = cell(size(files,1),1);
for i = 1:size(files,1)
    if isfile(files{i,2}), L = load(files{i,2},'R'); R{i} = L.R; end
end
R0 = R{1};
q0 = ankle(R0);

fprintf('\n%-20s %8s %9s %13s\n','caso','COT','dCOT %','RMS q_ank deg');
for i = 1:numel(R)
    if isempty(R{i}), fprintf('%-20s (sin resultado)\n', files{i,1}); continue; end
    cot = R{i}.metabolics.Bhargava2004.COT(1);
    q = ankle(R{i});
    fprintf('%-20s %8.4f %+8.2f%% %13.2f\n', files{i,1}, cot, ...
        100*(cot/R0.metabolics.Bhargava2004.COT(1)-1), rms(q-q0));
end

for i = 2:numel(R)
    if isempty(R{i}), continue; end
    fprintf('\n--- %s : R.orthosis.separate ---\n', files{i,1});
    fprintf('%-22s %7s %9s %9s %9s %9s\n','variable','lado','min','max','media','max|.|');
    for s = 1:numel(R{i}.orthosis.separate)
        sep = R{i}.orthosis.separate{s};
        side = 'r'; if s == 2, side = 'l'; end
        for f = 1:numel(fld)
            if ~isfield(sep, fld{f}), continue; end
            v = sep.(fld{f})(:);
            nn = sum(isnan(v)); v = v(~isnan(v));
            fprintf('%-22s %7s %9.3g %9.3g %9.3g %9.3g', fld{f}, side, min(v), max(v), mean(v), max(abs(v)));
            if nn, fprintf('  (%d NaN)', nn); end
            fprintf('\n');
        end
    end
    sep = R{i}.orthosis.separate{1};
    d = sep.tau_human_ST(:)-sep.tau_motor(:);
    fprintf('  tau_human_ST - tau_motor (r): max|.| = %.3g Nm\n', max(abs(d(~isnan(d)))));
end

% SO2: lo que reciben los separados (Zhang no tiene interfaz)
if ~isempty(R0) && isfield(R0,'orthosis') && isfield(R0.orthosis,'separate')
    fprintf('\nSO2 R.orthosis.separate{1}: %s\n', strjoin(fieldnames(R0.orthosis.separate{1})', ', '));
end

function q = ankle(R)
    h = R.colheaders.coordinates;
    q = R.kinematics.Qs(:, strcmp(h,'ankle_angle_r'));
end
