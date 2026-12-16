%% SO1_noexo.m - SO1: baseline gait1018 without exo (quasi-random initial guess).
clear
close all
clc
pathRepo = 'C:\PredSim\exo_project';
addpath('C:\PredSim')
addpath('C:\PredSim\DefaultSettings')
%% Initialize S
[S] = initializeSettings('gait1018');
%% Settings
S.subject.name = 'gait1018';
S.misc.save_folder = fullfile(pathRepo,'PredSimResults',S.subject.name);
S.solver.IG_selection = 'quasi-random';
osim_path = fullfile(pathRepo,'Subjects',S.subject.name,[S.subject.name '.osim']);
%% Run predictive simulations
[savename] = runPredSim(S, osim_path);