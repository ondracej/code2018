

%AnalysisDir = 'G:\Tadpoles\10Tadpoles_Grp4-Perturbation\10Tadpoles_20190729_12-59\Videos\';
AnalysisDir = 'G:\Tadpoles\10Tadpoles_Grp4-Perturbation\10-Tadpoles_20190731_15-27\Videos\';

groupActivity(AnalysisDir, 'Seed', 5);        % 1. rough circle + clicking
%groupActivity(AnalysisDir, 'DrawExclude', true, 'Preview', 3);
R = groupActivity(AnalysisDir, 'OutFolder', 'night_v2to13', 'DrawExclude', true, 'Preview', 3);
R = groupActivity(AnalysisDir, 'CheckMotion', 5, 'OutFolder', 'night_v2to13');

groupActivity(AnalysisDir, 'Preview', 3, 'OutFolder', 'night_v2to13');     % 2. check the detections
 %groupActivity(AnalysisDir, 'Preview', 3, 'MinContrast', [0.2 0.2]);

% Final Run with Drift
D = groupActivity(AnalysisDir, 'OutFolder', 'night_v2to13', 'Drift', 30);   % one sample every 30 s

%%
% 1. dense drift (overnight: with your MATLAB speed roughly 3-4 h at every 2 s; 'Drift', 5 takes ~1.5 h)
D = groupActivity(AnalysisDir, 'OutFolder', 'night_v2to13', 'Drift', 2);

% 2. analyses incl. playbacks (minutes)
A = groupAnalysis('night_v2to13\drift.mat', ...
                  'PlaybackLog', 'G:\...\Playbacks_0731.txt', ...
                  'StartTime', datenum(2019,7,31,17,27,0));   % start of video 002!

A = groupAnalysis('night_v2to13\drift.mat', 'SwimPx', 8, ...
                  'PlaybackLog', 'G:\Tadpoles\10Tadpoles_Grp4-Perturbation\10-Tadpoles_20190731_15-27\Playback.txt', ...
                  'StartTime', datenum(2019,7,31,17,27,16));   % first frame of video 002



R = groupActivity(AnalysisDir, 'StartTime', datenum(2019,7,31,15,27,0));   % 3. full run
A = groupAnalysis('groupActivity_results\results.mat');                       % 4. analyses

%%
groupActivity('G:\Tadpoles\10Tadpoles_Grp4-Perturbation\10Tadpoles_20190729_12-59\Videos\', 'Seed', 5);                 % click (once per group)
R = groupActivity('G:\Tadpoles\10Tadpoles_Grp4-Perturbation\10Tadpoles_20190729_12-59\Videos\', 'StartTime', ...);       % rerun, now calibrated
A = groupAnalysis('groupActivity_results\results.mat');    % analyses: minutes



%%

Night1 = 'G:\Tadpoles\10Tadpoles_Grp4-Perturbation\10-Tadpoles_20190731_15-27\Videos\';
Night2 = 'G:\Tadpoles\10Tadpoles_Grp4-Perturbation\10-Tadpoles_20190801_21-42\Videos';
% night 1 (31 Jul) - folder exists, clicks and check are done
E1 = groupActivity(Night1, 'OutFolder', 'night_v2to13', 'Events', true, ...
     'PlaybackLog', 'G:\Tadpoles\10Tadpoles_Grp4-Perturbation\10-Tadpoles_20190731_15-27\Playback.txt', 'StartTime', datenum(2019,7,31,17,27,16));

% night 2 - its own folder: if camera and jar didn't move, copy roi.mat and
% exclude_extra.mat over and check with 'Preview'; then click once and check movement
groupActivity(Night2, 'OutFolder', 'Night2', 'Seed', 5);
groupActivity(Night2, 'OutFolder', 'Night2', 'CheckMotion', 5);
E2 = groupActivity(Night2, 'OutFolder', 'night2', 'Events', true, ...
     'PlaybackLog', 'G:\Tadpoles\10Tadpoles_Grp4-Perturbation\10-Tadpoles_20190801_21-42\Stims.txt', 'StartTime', datenum(2019,8,01,21,42,57));   % first frame of the first analysed video

% pooled
P = playbackAnalysis({'night_v2to13\events.mat', 'Night2\events.mat'});

%%
V3 = 'G:\Tadpoles\3Tadpoles_perturbation\3Tadpoles_20190805_17-42\Videos\';
out = 'analysis_3T_0805';
groupActivity(V3, 'NAnimals',3, 'OutFolder',out, 'Seed',8);         % more frames, only 3 clicks each
groupActivity(V3, 'NAnimals',3, 'OutFolder',out, 'DrawExclude','true', 'BodyScale',2); % speaker/cable edge
groupActivity(V3,'NAnimals',3,'BodyScale',2,'OutFolder',out,'Preview',4);
groupActivity(V3, 'NAnimals',3, 'OutFolder',out, 'CheckMotion',20, 'BodyScale',2);
groupActivity(V3,'NAnimals',3,'BodyScale',2,'OutFolder',out,'ClassExamples',6,'CalibrateSwim',false);

groupActivity(V3,'NAnimals',3,'BodyScale',2,'OutFolder',out,'ClassExamples',6, ...
    'CalibrateSwim',false,'InPlacePx',[20 14]);

groupActivity(V3,'NAnimals',3,'BodyScale',2,'OutFolder',out,'Preview',4,'BodyMinContrast',[0.12 0.25]);


%%
groupActivity(V3,'NAnimals',3,'BodyScale',2,'OutFolder',out,'Events',true,'CalibrateSwim',false, ...
    'InPlacePx',[20 14],'BodyMinContrast',[0.125 0.2], ...
    'PlaybackLog','G:\Tadpoles\3Tadpoles_perturbation\3Tadpoles_20190805_17-42\Playbacks.txt', ...
    'StartTime',datenum(2019,8,5,17,42,46));

P = playbackAnalysis({fullfile(out,'events.mat')},'BodyScale',2,'InPlacePx',[20 14]);

%% Scoring events

%  20190807_21-08 - Night Playbacks

scoreEvents(V3, 'Mode', 'degradepreview', 'ROI', [339 292 232])

out = 'analysis_3T_0807_21-08_darkTest_radius'; 
V3  = 'G:\Tadpoles\3Tadpoles_perturbation\3Tadpoles_20190807_21-08\Videos';
log = 'G:\Tadpoles\3Tadpoles_perturbation\3Tadpoles_20190807_21-08\Playbacks.txt';
scoreEvents(V3, 'PlaybackLog', log, 'StartTime', datenum(2019,8,7,21,08,34), ...
    'ROI', [339 292 232], 'Loop', false, 'Phase', 'both', 'SwimRadius', 30, 'Degrade', 30, 'DegradeContrast', 0.3, 'OutFolder', fullfile(out,'scoring_both_new_radius'), 'Review', true)
% 
% scoreEvents(V3, 'PlaybackLog', log, 'StartTime', datenum(2019,8,7,21,08,34), 'ROI', [339 292 232],...
%     'Phase', 'light', 'Loop', false, 'OutFolder', fullfile(out,'scoring_light'))


%  20190805_17-42 - DayPlaybacks
out1 = 'analysis_3T_0805_17-42_darkTest_radius'; 
V1  = 'G:\Tadpoles\3Tadpoles_perturbation\3Tadpoles_20190805_17-42\Videos';
log1 = 'G:\Tadpoles\3Tadpoles_perturbation\3Tadpoles_20190805_17-42\Playbacks.txt';
scoreEvents(V1, 'PlaybackLog', log1, 'StartTime', datenum(2019,8,5,17,42,46), ...
    'ROI', [339 292 232], 'Loop', false, 'Phase', 'both', 'SwimRadius', 30, 'Degrade', 30, 'DegradeContrast', 0.3, 'OutFolder', fullfile(out1,'scoring_both_new_radius'), 'Review', true)

%  20190804_12-35 - DayPlaybacks
out2 = 'analysis_3T_0804_12-35_test2'; 
V2  = 'G:\Tadpoles\3Tadpoles_perturbation\3Tadpoles_20190804_12-35\Videos';
log2 = 'G:\Tadpoles\3Tadpoles_perturbation\3Tadpoles_20190804_12-35\Playbacks_2.txt';
scoreEvents(V2, 'PlaybackLog', log2, 'StartTime', datenum(2019,8,4,12,35,42), ...
    'ROI', [339 292 232], 'Loop', false, 'Phase', 'both', 'SwimRadius', 30, 'Degrade', 30, 'DegradeContrast', 0.3, 'OutFolder', fullfile(out2,'scoring_both_new_radius'), 'Review', true)

%  20190804_12-35 - Night Playbacks
out4 = 'analysis_3T_0803_11-35_darkTest_radius_TEST'; 
V4  = 'G:\Tadpoles\3Tadpoles_perturbation\3Tadpoles_20190803_11-35\Videos';
log4 = 'G:\Tadpoles\3Tadpoles_perturbation\3Tadpoles_20190803_11-35\Playbacks.txt';
scoreEvents(V4, 'PlaybackLog', log4, 'StartTime', datenum(2019,8,3,11,35,14), ...
    'ROI', [339 292 232], 'Loop', false, 'Phase', 'both', 'SwimRadius', 30, 'Degrade', 30, 'DegradeContrast', 0.3, 'OutFolder', fullfile(out4,'scoring_both_new_radius'), 'Review', true)


% %  20190803_11-35 - DayPlaybacks - Here the cable is in another place
% out4 = 'analysis_3T_0803_11-35'; 
% V4  = 'G:\Tadpoles\3Tadpoles_perturbation\3Tadpoles_20190803_11-35\Videos';
% log4 = 'G:\Tadpoles\3Tadpoles_perturbation\3Tadpoles_20190803_11-35\Playbacks.txt';
% scoreEvents(V4, 'PlaybackLog', log4, 'StartTime', datenum(2019,8,3,11,35,14), ...
%     'ROI', [339 292 232], 'Phase', 'both', 'OutFolder', fullfile(out4,'scoring_both'), 'Review', true)
% 

R = scoreEvents([], 'Mode','analyze', 'Files', { ...
    fullfile('analysis_3T_0807_21-08','scoring_both','scores.mat'), ...
    fullfile('analysis_3T_0805_17-42','scoring_both','scores.mat'), ...
    fullfile('analysis_3T_0804_12-35','scoring_both','scores.mat')})



R = scoreEvents([], 'Mode','analyze', 'Files', { ...
    fullfile('analysis_3T_0807_21-08_darkTest_radius','scoring_both_new_radius','scores.mat'), ...
    fullfile('analysis_3T_0805_17-42_darkTest_radius','scoring_both_new_radius','scores.mat'), ...
    fullfile('analysis_3T_0803_11-35_darkTest_radius','scoring_both_new_radius','scores.mat'), ...
    fullfile('analysis_3T_0804_12-35','scoring_both_new_radius','scores.mat')})



f  = fullfile('analysis_3T_0807_21-08_darkTest_radius','scoring_both_new_radius','scores.mat');
x  = load(f); S = x.S; E = x.E2;
t0 = datenum(2019,8,7,21,8,34);                      % first frame of that night
edges = [21 24 27 30 33];                            % 21-24h, 0-3h, 3-6h, 6-9h (hours after midnight +24)
for b = 1:numel(edges)-1
    q = 0; n = 0;
    for c = find([S.done] & ~[S.skipped])
        e = E([E.id] == S(c).id);
        if e.phase ~= 0, continue; end               % real dark clips only
        h = mod((t0 + e.t/86400) * 24, 24); if h < 12, h = h + 24; end
        if h >= edges(b) && h < edges(b+1)
            q = q + sum(S(c).before == 0); n = n + numel(S(c).before);
        end
    end
    fprintf('%02d-%02d h: quiet %3.0f%% (%d/%d)\n', mod(edges(b),24), mod(edges(b+1),24), 100*q/max(n,1), q, n);
end


files = {fullfile('analysis_3T_0807_21-08_darkTest_radius','scoring_both_new_radius','scores.mat'), ...
         fullfile('analysis_3T_0804_12-35','scoring_both_new_radius','scores.mat'), ...
         fullfile('analysis_3T_0803_11-35_darkTest_radius','scoring_both_new_radius','scores.mat')};

offH  = 20 + 38/60 + 54/3600;                       % lights off, clock hours
edges = 0:3:12;                                     % hours after lights-off
Q = zeros(numel(files), numel(edges)-1); N = Q;
for f = 1:numel(files)
    x = load(files{f}); S = x.S; E = x.E2; t0 = x.info2.options.StartTime;
    for c = find([S.done] & ~[S.skipped])
        e = E([E.id] == S(c).id);
        if e.phase ~= 0, continue; end                      % real dark clips only
        h = mod(mod((t0 + e.t/86400) * 24, 24) - offH, 24);  % hours after lights-off
        b = find(h >= edges(1:end-1) & h < edges(2:end), 1);
        if isempty(b), continue; end
        Q(f,b) = Q(f,b) + sum(S(c).before == 0); N(f,b) = N(f,b) + numel(S(c).before);
    end
end
for b = 1:numel(edges)-1
    fprintf('%2d-%2d h after lights-off:', edges(b), edges(b+1));
    for f = 1:numel(files), fprintf('   night %d: %3.0f%% (%d/%d)', f, 100*Q(f,b)/max(N(f,b),1), Q(f,b), N(f,b)); end
    fprintf('   pooled: %3.0f%% (%d/%d)\n', 100*sum(Q(:,b))/max(sum(N(:,b)),1), sum(Q(:,b)), sum(N(:,b)));
end

R = scoreEvents([], 'Mode','analyze', 'Files', {fullfile(out,'scoring','scores.mat')});


%% To check if sounds can be detected from water movment, didnt work.. 
S = soundSignature(Night1, 'Mode','check', ...
    'PlaybackLog','G:\Tadpoles\10Tadpoles_Grp4-Perturbation\10-Tadpoles_20190731_15-27\Playback.txt', ...
    'StartTime', datenum(2019,7,31,17,27,16), 'ROI', [328 290 252]);   % or [328 290 252]


%% Space map

out = 'analysis_3T_0805'; 
V = 'G:\Tadpoles\3Tadpoles_perturbation\3Tadpoles_20190805_17-42\Videos\';
groupActivity(V,'NAnimals',3,'BodyScale',2,'OutFolder',out,'CalibrateSwim',false, ...
    'InPlacePx',[20 14],'BodyMinContrast',[0.125 0.2],'Drift',10);
M = spaceMaps({fullfile(out,'drift.mat')}, ...
              'Background', fullfile(V,'3Tadpoles_20190805_17-42_001.avi'));