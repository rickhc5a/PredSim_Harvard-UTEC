%% make_IG_with_exo.m - Builds the initial guess (.mot) including the exo hinge coordinates.
% --------------------------------------------------------------------------
% make_IG_with_exo
%   Builds an initial-guess .mot for the hinge subject: PredSim's default
%   gait guess (OCP\IK_Guess_Full_GC.mot) + one extra column per exo hinge
%   coordinate (ankle_exo_angle_<side>).
%
%   Why: the data-informed guess needs a column for EVERY coordinate of the
%   model. The default file has the 31 human coordinates only (checked:
%   they match the Falisse model exactly), so the new exo coordinate would
%   make PredSim fail while building the guess.
%
%   Hinge column = gain * ankle_angle_<side>, with gain = -0.83. On the test
%   model, the hinge angle that keeps the exo shank aligned with the tibia was
%   -0.83 * ankle angle (ratio measured at +0.20 and -0.15 rad; the residual
%   rotation error was about 0.03 rad). It is only an initial guess: it makes
%   the cuff springs start close to zero force instead of stretched.
%
%   NOT RUN by the author (no MATLAB available when written).
% --------------------------------------------------------------------------
clear; clc

%% USER SETTINGS ---------------------------------------------------------
pathRepo = 'C:\PredSim';
subject  = 'Falisse_et_al_2022_exo_hinge';
sides    = {'r'};      % must match the sides used in add_exo_ankle_hinge.m
gain     = -0.83;      % hinge angle = gain * ankle angle
%% -----------------------------------------------------------------------

f_in  = fullfile(pathRepo,'OCP','IK_Guess_Full_GC.mot');
f_out = fullfile(pathRepo,'Subjects',subject,'IK_Guess_Full_GC_exo.mot');
if ~isfile(f_in), error('Not found: %s', f_in); end

txt   = fileread(f_in);
lines = regexp(txt, '\r\n|\n|\r', 'split');
iEnd  = find(startsWith(strtrim(lines), 'endheader'), 1);
if isempty(iEnd), error('No "endheader" line in %s', f_in); end

head = lines(1:iEnd);
cols = strsplit(strtrim(lines{iEnd+1}));
rows = lines(iEnd+2:end);
rows = rows(~cellfun(@(s) isempty(strtrim(s)), rows));

data = zeros(numel(rows), numel(cols));
for i = 1:numel(rows)
    v = sscanf(rows{i}, '%f')';
    if numel(v) ~= numel(cols)
        error('Row %d has %d values, expected %d.', i, numel(v), numel(cols));
    end
    data(i,:) = v;
end

for k = 1:numel(sides)
    iA = find(strcmp(cols, ['ankle_angle_' sides{k}]), 1);
    if isempty(iA), error('Column ankle_angle_%s not found in the guess file.', sides{k}); end
    cols{end+1}   = ['ankle_exo_angle_' sides{k}]; %#ok<SAGROW>
    data(:,end+1) = gain * data(:,iA);             %#ok<SAGROW>
end

% update the column count in the header
for i = 1:numel(head)
    if startsWith(strtrim(head{i}), 'nColumns=')
        head{i} = sprintf('nColumns=%d', numel(cols));
    end
end

fid = fopen(f_out, 'w');
for i = 1:numel(head)
    fprintf(fid, '%s\n', head{i});
end
fprintf(fid, '%s\t', cols{1:end-1});
fprintf(fid, '%s\n', cols{end});
fmt = [repmat('%.8f\t', 1, numel(cols)-1) '%.8f\n'];
fprintf(fid, fmt, data');
fclose(fid);

fprintf('Saved: %s (%d rows, %d columns)\n', f_out, size(data,1), numel(cols));
