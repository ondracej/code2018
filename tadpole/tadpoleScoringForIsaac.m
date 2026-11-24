%% Tadpole Scoring for Isaac

%%  1) 20190807_21-08 

dir1 = 'G:\Tadpoles\3Tadpoles_perturbation\3Tadpoles_20190807_21-08\'; % path to data dir

out1 = 'analysis_3T_08-07_21-08'; 
V1  = [dir1 'Videos'];
log1 = [dir1 'Playbacks.txt'];
scoreEvents(V1, 'PlaybackLog', log1, 'StartTime', datenum(2019,8,7,21,08,34), ...
    'ROI', [339 292 232], 'Loop', false, 'Phase', 'both', 'SwimRadius', 30, 'Degrade', 30, 'DegradeContrast', 0.3, 'OutFolder', fullfile(out1,'scoring_both_new_radius_Isaac'), 'Review', true)

%% 2) 20190805_17-42 

dir2 = 'G:\Tadpoles\3Tadpoles_perturbation\3Tadpoles_20190805_17-42\'; % path to data dir

out2 = 'analysis_3T_08-05_17-42'; 
V2  = [dir2 'Videos'];
log2 = [dir2 'Playbacks.txt'];
scoreEvents(V2, 'PlaybackLog', log2, 'StartTime', datenum(2019,8,5,17,42,46), ...
    'ROI', [339 292 232], 'Loop', false, 'Phase', 'both', 'SwimRadius', 30, 'Degrade', 30, 'DegradeContrast', 0.3, 'OutFolder', fullfile(out2,'scoring_both_new_radius_Isaac'), 'Review', true)

%% 3) 20190804_12-35 

dir3 = 'G:\Tadpoles\3Tadpoles_perturbation\3Tadpoles_20190804_12-35\'; % path to data dir

out3 = 'analysis_3T_08-04_12-35'; 
V3  = [dir3 'Videos'];
log3 = [dir3 'Playbacks_2.txt'];
scoreEvents(V3, 'PlaybackLog', log3, 'StartTime', datenum(2019,8,4,12,35,42), ...
    'ROI', [339 292 232], 'Loop', false, 'Phase', 'both', 'SwimRadius', 30, 'Degrade', 30, 'DegradeContrast', 0.3, 'OutFolder', fullfile(out3,'scoring_both_new_radius_Isaac'), 'Review', true)

%% 4) 20190803_11-35 

dir4 = 'G:\Tadpoles\3Tadpoles_perturbation\3Tadpoles_20190803_11-35\'; % path to data dir

out4 = 'analysis_3T_0803_11-35'; 
V4  = [dir4 'Videos'];
log4 = [dir4 'Playbacks.txt'];
scoreEvents(V4, 'PlaybackLog', log4, 'StartTime', datenum(2019,8,3,11,35,14), ...
    'ROI', [339 292 232], 'Loop', false, 'Phase', 'both', 'SwimRadius', 30, 'Degrade', 30, 'DegradeContrast', 0.3, 'OutFolder', fullfile(out4,'scoring_both_new_radius_Isaac'), 'Review', true)

