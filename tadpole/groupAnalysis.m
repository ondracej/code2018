function A = groupAnalysis(in, varargin)
%GROUPANALYSIS  Group-level rest, synchrony, light responses, space use,
%spread of activity and playback responses - without identities.
%
%   A = groupAnalysis(R)        % R from a full groupActivity run (results.mat)
%   A = groupAnalysis(D)        % D from groupActivity(..., 'Drift', s) (drift.mat)
%   A = groupAnalysis('night_v2to13/drift.mat', 'PlaybackLog', 'Playbacks.txt', ...
%                     'StartTime', datenum(2019,7,31,17,27,0))
%
%   ACTIVE animals are
%     - with D (recommended): animals classed as SWIMMING (body moved more
%       than SwimPx in 1 s, threshold calibrated on your movement check).
%       Only animals that were detected and followed count, so the number
%       of animals per sample (n) varies; all measures account for that.
%       Drifting and still animals are reported alongside.
%     - with R: spots counted as moving in each frame (incl. drift).
%
%   1. SYNCHRONY / COLLECTIVE REST (windows of 'SyncWin', default 10 min)
%      If animals were independent, the number active at a moment would be
%      binomial (n animals, probability p each):
%        dispersion  = observed variance / binomial variance
%                      > 1: animals become active / stop together
%        quietIndex  = observed P(none active) / chance P(none active)
%                      > 1: the group rests together more than chance
%      Whole-group quiet bouts (no animal active) vs. chance durations.
%   2. LIGHT SWITCHES: fraction active per minute around each switch;
%      response; trend in the hours before (anticipation).
%   3. SPACE USE: distance from the dish centre of active / drifting /
%      still animals, light vs dark.
%   4. SPREAD: after a whole-group quiet period, is the next animal to
%      become active closer to the first one than a random group member?
%   5. PLAYBACKS (with 'PlaybackLog' and 'StartTime'): fraction active
%      around each sound vs. matched control times without sound (same
%      phase, >= 'MinDistanceMin' from any sound), split by the group's
%      state before the event (quiet / active).
%
%   Options
%     'NAnimals'       default 10 (used with R)
%     'SyncWin'        s, default 600
%     'QuietSec'       s of whole-group quiet before an onset, default 3
%     'SpreadWin'      s, default 10
%     'TransWin'       [before after] min, default [60 120]
%     'AnticipH'       h before a switch for the trend, default 3
%     'PlaybackLog'    log file(s) with "Sound at time hh:mm:ss.fff"
%     'StartTime'      datenum of time 0 of the analysis = first frame of
%                      the first analysed video (e.g. video 2!)
%     'PBWin'          [before after] s around events, default [60 60]
%     'RespWin'        s after the event for the response, default 5
%     'BaseWin'        s before the event for state / baseline, default 30
%     'NControls'      control times per playback, default 5
%     'MinDistanceMin' default 10
%     'Seed'           random seed for controls, default 1
%     'SwimPx'         drift input: re-classify with this swimming threshold
%                      (px in 1 s; one value for BOTH phases, or [dark light]).
%                      Default: the value used in the drift run. For light vs.
%                      dark comparisons use ONE value, e.g. 8.
%     'StillPx'        drift input: still = less than this in 3 s (default:
%                      as in the drift run)
%     'InPlacePx'      drift input: in place (back and forth) = path over 3 s
%                      longer than this with little net displacement
%                      (default: as in the drift run; needs a drift run with
%                      0.5-s steps)
%     'Sensitivity'    swimming thresholds (px/s) for the robustness table
%                      (default [4 6 8 10 12 16])
%     'OutFolder', 'Plot'

    p = inputParser;
    p.addParameter('NAnimals', 10);
    p.addParameter('SyncWin', 600);
    p.addParameter('QuietSec', 3);
    p.addParameter('SpreadWin', 10);
    p.addParameter('TransWin', [60 120]);
    p.addParameter('AnticipH', 3);
    p.addParameter('PlaybackLog', '');
    p.addParameter('StartTime', []);
    p.addParameter('PBWin', [60 60]);
    p.addParameter('RespWin', 5);
    p.addParameter('BaseWin', 30);
    p.addParameter('NControls', 5);
    p.addParameter('MinDistanceMin', 10);
    p.addParameter('Seed', 1);
    p.addParameter('SwimPx', []);
    p.addParameter('StillPx', []);
    p.addParameter('InPlacePx', []);
    p.addParameter('Sensitivity', [4 6 8 10 12 16]);
    p.addParameter('OutFolder', '');
    p.addParameter('Plot', true);
    p.parse(varargin{:});
    opt = p.Results;

    src = '';
    if ischar(in) || isstring(in)
        src = char(in); tmp = load(src);
        if isfield(tmp, 'D'), in = tmp.D; else, in = tmp.R; end
    end
    if isempty(opt.OutFolder)
        if ~isempty(src), opt.OutFolder = fullfile(fileparts(src), 'analysis');
        else, opt.OutFolder = 'groupAnalysis_results'; end
    end
    if ~exist(opt.OutFolder, 'dir'), mkdir(opt.OutFolder); end

    A.sensitivity = [];
    if isfield(in, 'samples')
        A.sensitivity = sensitivity(in, opt);
        in = reclassify(in, opt);
    end
    X = commonSeries(in, opt);
    fprintf('\n%s: %d time points, %.1f h, interval %.2f s; active = %s\n', X.source, ...
            numel(X.t), (X.t(end) - X.t(1)) / 3600, X.dt, X.label);
    if X.dt > 5
        fprintf(['  NOTE: samples are %.0f s apart. Bouts, spread and playback responses need ', ...
                 'dense sampling (e.g. ''Drift'', 2).\n'], X.dt);
    end

    A.options = opt;
    A.source = X.source;
    if isfield(in, 'classUsed'), A.classUsed = in.classUsed; end
    A.sync   = synchrony(X, opt);
    A.trans  = transitions(X, opt);
    A.space  = spaceUse(X);
    A.spread = spread(X, opt);
    A.playback = [];
    if ~isempty(opt.PlaybackLog)
        A.playback = playbacks(X, opt);
    end

    save(fullfile(opt.OutFolder, 'groupAnalysis.mat'), 'A');
    writeWindows(A.sync.windows, fullfile(opt.OutFolder, 'synchrony_windows.csv'));
    fprintf('\nSaved to %s\n', opt.OutFolder);
    if opt.Plot, plotAll(A, X, opt); end
end


% =========================================================================
% common representation
% =========================================================================
function X = commonSeries(in, opt)
% t, phase, k (active), n (animals considered), positions of active and of
% all animals per time point, class fractions.
    if isfield(in, 'samples')                      % drift results
        S = in.samples;
        X.source = 'drift samples';
        X.label = 'swimming';
        X.t = [S.t]'; X.phase = [S.phase]';
        X.k = [S.nSwim]'; X.n = [S.n]';
        X.drift = [S.nDrift]'; X.still = [S.nStill]';
        if isfield(S, 'nInPlace'), X.inPlace = [S.nInPlace]'; else, X.inPlace = zeros(size(X.still)); end
        X.act = cell(numel(S), 1); X.all = cell(numel(S), 1); X.cls = cell(numel(S), 1);
        X.actVec = cell(numel(S), 1);
        for i = 1:numel(S)
            v = S(i).vectors;
            if isempty(v)
                X.act{i} = zeros(0, 2); X.all{i} = zeros(0, 2); X.cls{i} = []; X.actVec{i} = zeros(0, 2);
                continue
            end
            X.act{i} = v(v(:, 7) == 2, 1:2);
            d3 = v(v(:, 7) == 2, 5:6); d1 = v(v(:, 7) == 2, 3:4);
            bad = any(~isfinite(d3), 2); d3(bad, :) = 3 * d1(bad, :);
            X.actVec{i} = d3;                       % where each swimmer goes in 3 s
            X.all{i} = v(:, 1:2);
            X.cls{i} = v(:, 7);                     % 0 still, 1 drift, 2 swim, 3 in place
        end
        X.roi = in.roi;
        X.k(X.n == 0) = NaN;
    else                                           % per-frame results
        R = in;
        X.source = 'per-frame results';
        X.label = 'moving (incl. drift)';
        N = opt.NAnimals;
        X.t = R.frames.t(:); X.phase = R.frames.phase(:);
        X.k = min(R.frames.nMoving(:), N);
        X.n = N * ones(size(X.t));
        X.drift = nan(size(X.t)); X.still = nan(size(X.t)); X.inPlace = nan(size(X.t));
        % active positions per frame
        X.act = repmat({zeros(0, 2)}, numel(X.t), 1);
        if ~isempty(R.moving.t)
            [tf, loc] = ismember(round(R.moving.t * 1000), round(X.t * 1000));
            for j = find(tf)'
                X.act{loc(j)}(end + 1, :) = [R.moving.x(j), R.moving.y(j)];
            end
        end
        X.actVec = repmat({zeros(0, 2)}, numel(X.t), 1);    % not available per frame
        % all animals: nearest body snapshot
        bt = [R.bodies.t];
        X.all = cell(numel(X.t), 1); X.cls = cell(numel(X.t), 1);
        for i = 1:numel(X.t)
            [~, bi] = min(abs(bt - X.t(i)));
            X.all{i} = R.bodies(bi).positions;
        end
        X.roi = R.roi;
    end
    X.dt = median(diff(X.t));
end


% =========================================================================
% 1. synchrony
% =========================================================================
function S = synchrony(X, opt)
    t = X.t; ph = X.phase; k = X.k; n = X.n;
    edges = t(1):opt.SyncWin:t(end) + opt.SyncWin;
    W = struct('tStart', {}, 'phase', {}, 'p', {}, 'P0obs', {}, 'P0exp', {}, ...
               'quietIndex', {}, 'dispersion', {});
    for i = 1:numel(edges) - 1
        m = t >= edges(i) & t < edges(i + 1) & isfinite(k) & n > 0;
        if sum(m) < 15 || numel(unique(ph(m))) > 1, continue; end
        kk = k(m); nn = n(m);
        pm = sum(kk) / sum(nn);
        w.tStart = edges(i); w.phase = ph(find(m, 1)); w.p = pm;
        w.P0obs = mean(kk == 0);
        w.P0exp = mean((1 - pm) .^ nn);
        if w.P0exp >= 0.005, w.quietIndex = w.P0obs / w.P0exp; else, w.quietIndex = NaN; end
        w.dispersion = sum((kk - nn * pm) .^ 2) / max(sum(nn * pm * (1 - pm)), eps);
        W(end + 1) = w; %#ok<AGROW>
    end
    S.windows = W;
    names = {'dark', 'light'};
    fprintf('\n1. SYNCHRONY / COLLECTIVE REST (active = %s; windows %g min)\n', X.label, opt.SyncWin / 60);
    fprintf('   %-5s %8s %10s %10s %10s %11s %15s\n', 'Phase', 'p(active)', 'P(none)', ...
            'chance', 'quietIdx', 'dispersion', 'quiet bout (s)');
    for q = [1 0]
        sel = [W.phase] == q;
        if ~any(sel), continue; end
        b = quietBouts(t, k, ph, q, X.dt);
        P0exp = mean([W(sel).P0exp]);
        r.phase = names{q + 1};
        r.pActive = mean([W(sel).p]);
        r.P0obs = mean([W(sel).P0obs]); r.P0exp = P0exp;
        r.quietIndex = medianFinite([W(sel).quietIndex]);
        r.dispersion = medianFinite([W(sel).dispersion]);
        r.dispersionP = signTestP(sum([W(sel).dispersion] > 1), sum(isfinite([W(sel).dispersion])));
        r.bouts = b; r.meanBout = mean(b); r.expMeanBout = X.dt / max(1 - P0exp, eps);
        if ~all(isnan(X.drift))
            m = ph == q & X.n > 0;
            r.fracDrift = sum(X.drift(m)) / sum(X.n(m));
            r.fracStill = sum(X.still(m)) / sum(X.n(m));
            r.fracInPlace = sum(X.inPlace(m)) / sum(X.n(m));
            fprintf('   %-5s classes: still %.0f%%, in place %.0f%%, drifting %.0f%%, swimming %.0f%%\n', ...
                    names{q + 1}, 100 * r.fracStill, 100 * r.fracInPlace, 100 * r.fracDrift, ...
                    100 * sum(X.k(m)) / sum(X.n(m)));
        end
        S.(names{q + 1}) = r;
        fprintf('   %-5s %8.3f %9.1f%% %9.1f%% %10.2f %7.2f (p=%.2g) %6.1f (chance %.1f)\n', ...
                r.phase, r.pActive, 100 * r.P0obs, 100 * r.P0exp, r.quietIndex, r.dispersion, ...
                r.dispersionP, r.meanBout, r.expMeanBout);
    end
    fprintf(['   dispersion > 1: animals become active / stop together (p: sign test over windows).\n', ...
             '   quietIdx > 1: the whole group is quiet together more often than chance.\n']);
end


function b = quietBouts(t, k, ph, q, dt)
    quiet = k == 0 & ph == q;
    b = []; i = 1; n = numel(t);
    while i <= n
        if quiet(i)
            j = i;
            while j < n && quiet(j + 1) && (t(j + 1) - t(j)) < 2.5 * dt, j = j + 1; end
            b(end + 1) = t(j) - t(i) + dt; %#ok<AGROW>
            i = j + 1;
        else
            i = i + 1;
        end
    end
end


% =========================================================================
% 2. light switches
% =========================================================================
function T = transitions(X, opt)
    fprintf('\n2. LIGHT SWITCHES (fraction of animals %s)\n', X.label);
    t = X.t; ph = X.phase; f = X.k ./ X.n;
    sw = find(diff(ph) ~= 0);
    keep = true(size(sw));
    win = max(1, round(60 / X.dt));
    for i = 1:numel(sw)
        a = max(1, sw(i) - win); z = min(numel(ph), sw(i) + 1 + win);
        keep(i) = all(ph(a:sw(i)) == ph(sw(i))) && all(ph(sw(i) + 1:z) == ph(sw(i) + 1));
    end
    sw = sw(keep);
    binT = -opt.TransWin(1):1:opt.TransWin(2) - 1;
    T = struct('time', {}, 'type', {}, 'binMin', {}, 'active', {}, 'before', {}, ...
               'first5', {}, 'response', {}, 'trendBefore', {}, 'trendP', {});
    for i = 1:numel(sw)
        t0 = (t(sw(i)) + t(sw(i) + 1)) / 2;
        e.time = t0; e.type = ternary(ph(sw(i) + 1) == 0, 'lights-off', 'lights-on');
        y = nan(size(binT));
        for j = 1:numel(binT)
            m = t >= t0 + binT(j) * 60 & t < t0 + (binT(j) + 1) * 60 & isfinite(f);
            if sum(m) >= 1, y(j) = mean(f(m)); end
        end
        e.binMin = binT; e.active = y;
        e.before = meanFinite(y(binT >= -30 & binT < 0));
        e.first5 = meanFinite(y(binT >= 0 & binT < 5));
        e.response = e.first5 - e.before;
        m = t >= t0 - opt.AnticipH * 3600 & t < t0 - 60 & isfinite(f);
        [e.trendBefore, e.trendP] = trend(t(m), f(m));
        T(end + 1) = e; %#ok<AGROW>
        fprintf('   %-10s at %5.1f h: before %.2f, first 5 min %.2f; trend %g h before: %+.3f /h (p = %.2g)\n', ...
                e.type, t0 / 3600, e.before, e.first5, opt.AnticipH, e.trendBefore, e.trendP);
    end
    if isempty(T), fprintf('   no complete light switches found\n'); end
end


function [slope, pval] = trend(t, y)
    slope = NaN; pval = NaN;
    if numel(t) < 20, return; end
    e = floor((t - t(1)) / 60); u = unique(e);
    x = zeros(numel(u), 1); m = x;
    for i = 1:numel(u), x(i) = mean(t(e == u(i))) / 3600; m(i) = mean(y(e == u(i))); end
    n = numel(x);
    if n < 10, return; end
    Xm = [ones(n, 1), x - mean(x)];
    bb = Xm \ m; res = m - Xm * bb;
    r1 = sum(res(1:end - 1) .* res(2:end)) / sum(res .^ 2);
    nEff = max(3, n * (1 - r1) / (1 + r1));
    se = sqrt(sum(res .^ 2) / (n - 2) / sum((x - mean(x)) .^ 2)) * sqrt(n / nEff);
    slope = bb(2); tt = abs(slope / se); df = nEff - 2;
    pval = betainc(df / (df + tt ^ 2), df / 2, 0.5);
end


% =========================================================================
% 3. space use
% =========================================================================
function S = spaceUse(X)
    fprintf('\n3. SPACE USE (r: 0 = centre, 1 = edge of analysis circle; outer 20%% = 36%% of area)\n');
    roi = X.roi; names = {'dark', 'light'};
    edges = 0:0.05:1;
    S.edges = edges;
    hasCls = any(~cellfun(@isempty, X.cls));
    for q = [1 0]
        idx = find(X.phase == q);
        A = cell2mat(X.act(idx));
        s.rActive = radial(A, roi);
        s.xyActive = A;
        if hasCls
            P = cell2mat(X.all(idx)); C = cell2mat(X.cls(idx));
            s.rDrift = radial(P(C == 1, :), roi); s.rStill = radial(P(C == 0, :), roi);
            s.xyStill = P(C == 0, :);
        else
            s.rDrift = []; s.rStill = []; s.xyStill = zeros(0, 2);
        end
        s.hActive = hist01(s.rActive, edges); s.hDrift = hist01(s.rDrift, edges);
        s.hStill = hist01(s.rStill, edges);
        S.(names{q + 1}) = s;
        fprintf('   %-5s: %s median r %.2f (%.0f%% outer)', names{q + 1}, X.label, ...
                medianFinite(s.rActive), 100 * mean(s.rActive > 0.8));
        if hasCls
            fprintf('; drifting %.2f (%.0f%%); still %.2f (%.0f%%)', medianFinite(s.rDrift), ...
                    100 * mean(s.rDrift > 0.8), medianFinite(s.rStill), 100 * mean(s.rStill > 0.8));
        end
        fprintf('\n');
    end
end


function r = radial(P, roi)
    if isempty(P), r = []; return; end
    r = hypot(P(:, 1) - roi(1), P(:, 2) - roi(2)) / roi(3);
end


function h = hist01(x, edges)
    h = zeros(1, numel(edges) - 1);
    for i = 1:numel(h), h(i) = sum(x >= edges(i) & x < edges(i + 1)); end
    h = h / max(sum(h), 1);
end


% =========================================================================
% 4. spread of activity
% =========================================================================
function S = spread(X, opt)
    fprintf('\n4. SPREAD OF ACTIVITY (onsets after >= %g s with no animal %s)\n', opt.QuietSec, X.label);
    t = X.t; k = X.k; dt = X.dt;
    nQ = max(1, round(opt.QuietSec / dt));
    obsD = []; nullD = []; lat = []; latExp = []; phs = []; nSame = 0;
    F1all = zeros(0, 2); Q2all = zeros(0, 2); onsetIdx = []; V1all = zeros(0, 2); fAll = [];
    seedRandom(opt.Seed);
    i = nQ + 1;
    while i <= numel(t)
        if k(i) >= 1 && all(k(i - nQ:i - 1) == 0) && (t(i) - t(i - nQ)) < (nQ + 1.5) * dt ...
                && size(X.act{i}, 1) == 1
            F1 = X.act{i}; pth = F1; found = false;
            V1 = [];
            if ~isempty(X.actVec{i}), V1 = X.actVec{i}(1, :); end
            j = i + 1;
            while j <= numel(t) && t(j) - t(i) <= opt.SpreadWin
                Q = X.act{j};
                if ~isempty(Q)
                    dP = min(sqrt(bsxfun(@minus, Q(:, 1), pth(:, 1)') .^ 2 + ...
                                  bsxfun(@minus, Q(:, 2), pth(:, 2)') .^ 2), [], 2);
                    new = dP > 30;
                    if ~isempty(V1)
                        % not along the first animal's own swimming path (its
                        % 3-s displacement, extended to the time of sample j):
                        % that is most likely the same animal again
                        f = max(1, (t(j) - t(i)) / 3);
                        onPath = segDist(Q, F1, F1 + f * V1) <= 30;
                        nSame = nSame + sum(new & onPath);
                        new = new & ~onPath;
                    end
                    if any(new)
                        [obsD(end + 1), iq] = min(hypot(Q(new, 1) - F1(1), Q(new, 2) - F1(2))); %#ok<AGROW>
                        Qn = Q(new, :); F1all(end + 1, :) = F1; Q2all(end + 1, :) = Qn(iq, :); %#ok<AGROW>
                        onsetIdx(end + 1) = i; %#ok<AGROW>
                        if isempty(V1), V1all(end + 1, :) = [0 0]; else, V1all(end + 1, :) = V1; end %#ok<AGROW>
                        fAll(end + 1) = max(1, (t(j) - t(i)) / 3); %#ok<AGROW>
                        lat(end + 1) = t(j) - t(i); %#ok<AGROW>
                        found = true; break
                    end
                    pth = [pth; Q(~new, :)]; %#ok<AGROW>
                end
                j = j + 1;
            end
            if found
                % random other animal, excluded by the same rule as the observed
                % one (not within 30 px of the first animal or along its path)
                cand = eligible(X.all{i}, F1, V1all(end, :), fAll(end));
                if size(cand, 1) >= 2
                    d = hypot(cand(:, 1) - F1(1), cand(:, 2) - F1(2));
                    nullD(end + 1) = d(randi(numel(d))); %#ok<AGROW>
                else
                    nullD(end + 1) = NaN; %#ok<AGROW>
                end
                w = abs(t - t(i)) < 300 & isfinite(k) & X.n > 0;
                pm = sum(k(w)) / max(sum(X.n(w)), 1);
                rate = 1 - (1 - pm) ^ max(median(X.n(w)) - 1, 1);
                latExp(end + 1) = dt / max(rate, eps); %#ok<AGROW>
                phs(end + 1) = X.phase(i); %#ok<AGROW>
            end
            i = i + nQ;
        else
            i = i + 1;
        end
    end
    S.distance = obsD; S.nullDistance = nullD; S.latency = lat; S.expLatency = latExp; S.phase = phs;
    S.excludedSameAnimal = nSame;
    % control 2: places differ in how often animals there become active (e.g.
    % at the wall). The null animal is drawn from the animals present at the
    % onset, weighted by the activity rate of its location (active / all
    % animals per 20-px cell over the whole phase). Spread to neighbours =
    % the next active animal is closer than this location-weighted draw.
    S.weightedNullDistance = nan(size(obsD));
    rateMap = activityRate(X);
    for a = 1:numel(obsD)
        Pa = eligible(X.all{onsetIdx(a)}, F1all(a, :), V1all(a, :), fAll(a));
        if size(Pa, 1) < 2, continue; end
        d = hypot(Pa(:, 1) - F1all(a, 1), Pa(:, 2) - F1all(a, 2));
        w = rateAt(rateMap, Pa, phs(a));
        if sum(w) <= 0, continue; end
        c = cumsum(w) / sum(w);
        S.weightedNullDistance(a) = d(find(c >= rand, 1));
    end
    ok = isfinite(nullD); S.n = numel(obsD);
    if S.n >= 5
        % ties (comparison animal = the next active animal itself, < 3 px
        % apart) carry no information and are left out of the sign test
        ok = ok & abs(obsD - nullD) >= 3;
        S.fracCloser = mean(obsD(ok) < nullD(ok));
        S.pSign = signTestP(sum(obsD(ok) < nullD(ok)), sum(ok));
        fprintf(['   %d onsets with a second animal within %g s: distance median %.0f px vs %.0f px ', ...
                 'to a random other animal;\n   closer in %.0f%% (sign test p = %.2g). Latency median ', ...
                 '%.1f s (independent: %.1f s)\n'], S.n, opt.SpreadWin, median(obsD), ...
                medianFinite(nullD), 100 * S.fracCloser, S.pSign, median(lat), median(latExp));
        okW = isfinite(S.weightedNullDistance) & abs(obsD - S.weightedNullDistance) >= 3;
        S.fracCloserWeighted = mean(obsD(okW) < S.weightedNullDistance(okW));
        S.pWeighted = signTestP(sum(obsD(okW) < S.weightedNullDistance(okW)), sum(okW));
        fprintf(['   Control weighted by how active animals at each place generally are: median %.0f px;\n', ...
                 '   observed closer in %.0f%% (p = %.2g). Above 50%% = activity spreads to neighbours,\n', ...
                 '   not only because some places (e.g. the wall) are more active.\n'], ...
                medianFinite(S.weightedNullDistance), 100 * S.fracCloserWeighted, S.pWeighted);
    else
        S.fracCloser = NaN; S.pSign = NaN;
        fprintf('   too few onsets (%d)\n', S.n);
    end
end


% =========================================================================
% 5. playbacks
% =========================================================================
function P = playbacks(X, opt)
    fprintf('\n5. PLAYBACKS (fraction of animals %s)\n', X.label);
    if isempty(opt.StartTime)
        error('groupAnalysis:start', '''StartTime'' (datenum of time 0) is needed for playbacks.');
    end
    logs = opt.PlaybackLog; if ischar(logs), logs = {logs}; end
    tE = [];
    for i = 1:numel(logs), tE = [tE; readLogTimes(logs{i}, opt.StartTime)]; end %#ok<AGROW>
    tE = sort(tE);
    inRec = tE >= X.t(1) + opt.PBWin(1) & tE <= X.t(end) - opt.PBWin(2);
    fprintf('   %d sounds in the log, %d inside the analysed recording\n', numel(tE), sum(inRec));
    tE = tE(inRec);
    f = X.k ./ X.n; ph = X.phase; t = X.t;
    phaseAt = @(tt) interp1(t, ph, tt, 'nearest');
    % controls: same phase, far from any sound
    seedRandom(opt.Seed);
    tC = []; matched = [];
    for e = 1:numel(tE)
        for c = 1:opt.NControls
            for attempt = 1:5000
                tc = t(1) + opt.PBWin(1) + rand * (t(end) - t(1) - sum(opt.PBWin));
                if min(abs([tE; tC] - tc)) < opt.MinDistanceMin * 60, continue; end
                if phaseAt(tc) ~= phaseAt(tE(e)), continue; end
                tC(end + 1, 1) = tc; matched(end + 1, 1) = e; break %#ok<AGROW>
            end
        end
    end
    binW = max(X.dt, 1);
    rel = -opt.PBWin(1):binW:opt.PBWin(2);
    trace = @(tt) arrayfun(@(r) meanFinite(f(abs(t - (tt + r)) <= binW / 2 + 1e-6)), rel);
    P.rel = rel;
    P.tSound = tE; P.tControl = tC; P.matched = matched;
    P.traceSound = cell2mat(arrayfun(@(x) trace(x), tE, 'UniformOutput', false));
    P.traceControl = cell2mat(arrayfun(@(x) trace(x), tC, 'UniformOutput', false));
    base = rel >= -opt.BaseWin & rel < 0; resp = rel > 0 & rel <= opt.RespWin;
    rs = mean(P.traceSound(:, resp), 2, 'omitnan') - mean(P.traceSound(:, base), 2, 'omitnan');
    rc = mean(P.traceControl(:, resp), 2, 'omitnan') - mean(P.traceControl(:, base), 2, 'omitnan');
    bs = mean(P.traceSound(:, base), 2, 'omitnan'); bc = mean(P.traceControl(:, base), 2, 'omitnan');
    P.respSound = rs; P.respControl = rc; P.baseSound = bs; P.baseControl = bc;
    P.phaseSound = phaseAt(tE); P.phaseControl = phaseAt(tC);
    % state before the event: quiet / active (split at the median baseline of controls)
    cut = medianFinite(bc);
    names = {'dark', 'light'}; st = {'quiet before', 'active before'};
    fprintf(['   response = change in fraction %s, %g s after vs. %g s before the event\n', ...
             '   %-5s %-14s %9s %16s %16s %9s\n'], X.label, opt.RespWin, opt.BaseWin, 'Phase', ...
            'State', 'n sounds', 'sound response', 'control resp.', 'p');
    P.table = struct('phase', {}, 'state', {}, 'n', {}, 'sound', {}, 'control', {}, 'p', {});
    for q = [0 1]
        for s = 1:3
            ms = P.phaseSound == q; mc = P.phaseControl == q;
            if s == 1, ms = ms & bs < cut; mc = mc & bc < cut; lab = st{1};
            elseif s == 2, ms = ms & bs >= cut; mc = mc & bc >= cut; lab = st{2};
            else, lab = 'all'; end
            if sum(ms) < 2 || sum(mc) < 2, continue; end
            pv = rankSumP(rs(ms), rc(mc));
            P.table(end + 1) = struct('phase', names{q + 1}, 'state', lab, 'n', sum(ms), ...
                                      'sound', mean(rs(ms), 'omitnan'), ...
                                      'control', mean(rc(mc), 'omitnan'), 'p', pv);
            fprintf('   %-5s %-14s %9d %+15.3f %+15.3f %9.2g\n', names{q + 1}, lab, sum(ms), ...
                    mean(rs(ms), 'omitnan'), mean(rc(mc), 'omitnan'), pv);
        end
    end
    fprintf(['   p: rank-sum test sound vs. control responses. Times assume a steady file rate; check\n', ...
             '   the recording with realFrameRate (file numbers vs. time) before interpreting.\n']);
end


function tE = readLogTimes(file, startTime)
% Seconds since startTime of each "Sound at time hh:mm:ss.fff"; dates are
% assigned from startTime, moving to the next day when the clock wraps.
    txt = fileread(file);
    tk = regexp(txt, 'Sound at time\s+(\d{1,2}):(\d{2}):(\d{2}(?:\.\d+)?)', 'tokens');
    tE = nan(numel(tk), 1);
    day = floor(startTime); prev = startTime - 1 / 24;
    for k = 1:numel(tk)
        tod = (str2double(tk{k}{1}) + str2double(tk{k}{2}) / 60 + str2double(tk{k}{3}) / 3600) / 24;
        c = day + tod;
        while c < prev, day = day + 1; c = day + tod; end
        tE(k) = (c - startTime) * 86400; prev = c;
    end
end


function p = rankSumP(a, b)
% Two-sided Mann-Whitney test, normal approximation.
    a = a(isfinite(a)); b = b(isfinite(b));
    n1 = numel(a); n2 = numel(b);
    if n1 < 2 || n2 < 2, p = NaN; return; end
    [~, ~, r] = unique([a(:); b(:)]);
    x = [a(:); b(:)]; rk = zeros(size(x));
    [xs, o] = sort(x); i = 1;
    while i <= numel(xs)
        j = i; while j < numel(xs) && xs(j + 1) == xs(i), j = j + 1; end
        rk(o(i:j)) = (i + j) / 2; i = j + 1;
    end
    U = sum(rk(1:n1)) - n1 * (n1 + 1) / 2;
    mu = n1 * n2 / 2; sd = sqrt(n1 * n2 * (n1 + n2 + 1) / 12);
    z = (U - mu) / max(sd, eps);
    p = erfc(abs(z) / sqrt(2));
end


% =========================================================================
function m = medianFinite(x)
    x = x(isfinite(x)); if isempty(x), m = NaN; else, m = median(x); end
end


function m = meanFinite(x)
    x = x(isfinite(x)); if isempty(x), m = NaN; else, m = mean(x); end
end


function p = signTestP(s, n)
    if n == 0, p = NaN; return; end
    k = min(s, n - s); pk = 0;
    for i = 0:k
        pk = pk + exp(gammaln(n + 1) - gammaln(i + 1) - gammaln(n - i + 1) - n * log(2));
    end
    p = min(1, 2 * pk);
end


function writeWindows(W, file)
    fid = fopen(file, 'w');
    fprintf(fid, 'tStart_h,phase,pActive,P0obs,P0exp,quietIndex,dispersion\n');
    for i = 1:numel(W)
        fprintf(fid, '%.4f,%d,%.4f,%.4f,%.4f,%.4f,%.4f\n', W(i).tStart / 3600, W(i).phase, ...
                W(i).p, W(i).P0obs, W(i).P0exp, W(i).quietIndex, W(i).dispersion);
    end
    fclose(fid);
end


function plotAll(A, X, opt)
    cD = [0.25 0.25 0.55]; cL = [0.9 0.6 0.1];
    nRows = 2; if ~isempty(A.playback), nRows = 3; end
    figure('Color', 'w', 'Name', 'Group analysis', 'Position', [60 40 1150 330 * nRows]);

    subplot(nRows, 3, 1); hold on
    W = A.sync.windows; th = [W.tStart] / 3600;
    plot(th, [W.dispersion], '.-', 'Color', [0.6 0.1 0.1]); plot(th, [W.quietIndex], 'k.-');
    yline(1, ':'); xlabel('Time (h)'); ylabel('Index (1 = independent)');
    legend({'dispersion', 'quiet index'}, 'Location', 'best'); title(['Synchrony (' X.label ')']);

    subplot(nRows, 3, 2); hold on
    nm = {'light', 'dark'}; cc = {cL, cD};
    for q = 1:2
        if ~isfield(A.sync, nm{q}), continue; end
        b = sort(A.sync.(nm{q}).bouts);
        if isempty(b), continue; end
        stairs(b, 1 - (0:numel(b) - 1) / numel(b), 'Color', cc{q}, 'LineWidth', 1.5);
    end
    set(gca, 'YScale', 'log'); xlabel('Whole-group quiet bout (s)'); ylabel('Fraction longer');
    title('Collective quiet bouts'); legend(nm);

    subplot(nRows, 3, 3); hold on
    for i = 1:numel(A.trans)
        plot(A.trans(i).binMin, A.trans(i).active, 'Color', ternary(strcmp(A.trans(i).type, 'lights-off'), cD, cL));
    end
    xline(0, 'k:'); xlabel('Minutes from switch'); ylabel(['Fraction ' X.label]);
    title('Light switches (blue off, orange on)');

    subplot(nRows, 3, 4); hold on
    e = A.space.edges; ctr = (e(1:end - 1) + e(2:end)) / 2;
    lg = {};
    for q = {'light', 'dark'}
        s = A.space.(q{1}); c = ternary(strcmp(q{1}, 'light'), cL, cD);
        plot(ctr, s.hActive, '-', 'Color', c, 'LineWidth', 1.5); lg{end + 1} = [q{1} ' ' X.label]; %#ok<AGROW>
        if any(s.hStill), plot(ctr, s.hStill, '--', 'Color', c, 'LineWidth', 1.5); lg{end + 1} = [q{1} ' still']; end %#ok<AGROW>
    end
    xlabel('Distance from centre (r)'); ylabel('Fraction'); legend(lg, 'Location', 'northwest');
    title('Where animals are active / still');

    subplot(nRows, 3, 5); hold on
    for q = {'dark', 'light'}
        xy = A.space.(q{1}).xyStill;
        if size(xy, 1) > 10
            plot(xy(:, 1), xy(:, 2), '.', 'Color', ternary(strcmp(q{1}, 'light'), cL, cD), 'MarkerSize', 3);
        end
    end
    axis equal ij; title('Still animals (blue dark, orange light)');

    subplot(nRows, 3, 6); hold on
    S = A.spread;
    if S.n >= 5
        ok = isfinite(S.nullDistance);
        ed = linspace(0, max([S.distance, S.nullDistance(ok)]), 15); cx = (ed(1:end - 1) + ed(2:end)) / 2;
        plot(cx, hist01(S.distance, ed), 'k-', 'LineWidth', 1.5);
        plot(cx, hist01(S.nullDistance(ok), ed), 'k:', 'LineWidth', 1.5);
        legend({'next active animal', 'random other animal'});
        title(sprintf('Spread: closer in %.0f%% (p = %.2g)', 100 * S.fracCloser, S.pSign));
    else
        title('Spread: too few onsets');
    end
    xlabel('Distance to first active animal (px)'); ylabel('Fraction');

    if ~isempty(A.playback)
        Pb = A.playback;
        for q = [0 1]
            subplot(nRows, 3, 7 + q); hold on
            ms = Pb.phaseSound == q; mc = Pb.phaseControl == q;
            if any(mc)
                plot(Pb.rel, mean(Pb.traceControl(mc, :), 1, 'omitnan'), 'Color', [0.5 0.5 0.5], 'LineWidth', 1.5);
            end
            if any(ms)
                plot(Pb.rel, mean(Pb.traceSound(ms, :), 1, 'omitnan'), 'r', 'LineWidth', 1.5);
            end
            xline(0, 'k:'); xlabel('Time from event (s)'); ylabel(['Fraction ' X.label]);
            title(sprintf('Playbacks, %s (n = %d)', ternary(q, 'light', 'dark'), sum(ms)));
            legend({'control', 'sound'});
        end
    end
end


function out = ternary(c, a, b)
    if c, out = a; else, out = b; end
end


% =========================================================================
% drift results: re-classification and threshold robustness
% =========================================================================
function [m1, m3, ph] = driftVectors(D)
% 1-s and 3-s displacement of every followed animal, and its phase.
    V = []; ph = [];
    for i = 1:numel(D.samples)
        v = D.samples(i).vectors;
        if isempty(v), continue; end
        V = [V; v]; %#ok<AGROW>
        ph = [ph; repmat(D.samples(i).phase, size(v, 1), 1)]; %#ok<AGROW>
    end
    if isempty(V), m1 = []; m3 = []; return; end
    m1 = hypot(V(:, 3), V(:, 4)); m3 = hypot(V(:, 5), V(:, 6));
    m3(~isfinite(m3)) = 3 * m1(~isfinite(m3));     % as in the drift run
end


function D = reclassify(D, opt)
% Re-class every followed animal with SwimPx / StillPx (if given).
    sw = []; st = [];
    if isfield(D, 'options') && isfield(D.options, 'SwimPx'), sw = D.options.SwimPx; end
    if isfield(D, 'options') && isfield(D.options, 'StillPx'), st = D.options.StillPx; end
    if ~isempty(opt.SwimPx), sw = opt.SwimPx; end
    if ~isempty(opt.StillPx), st = opt.StillPx; end
    ip = [];
    if isfield(D, 'options') && isfield(D.options, 'InPlacePx'), ip = D.options.InPlacePx; end
    if ~isempty(opt.InPlacePx), ip = opt.InPlacePx; end
    if isempty(sw) || isempty(st), return; end
    if numel(sw) == 1, sw = [sw sw]; end
    for i = 1:numel(D.samples)
        v = D.samples(i).vectors;
        if isempty(v), continue; end
        p = D.samples(i).phase;
        if isempty(ip), ipp = []; else, ipp = ip(min(end, p + 1)); end
        v(:, 7) = classifyMoves(v, sw(p + 1), st, ipp);
        D.samples(i).vectors = v;
        D.samples(i).nSwim = sum(v(:, 7) == 2); D.samples(i).nDrift = sum(v(:, 7) == 1);
        D.samples(i).nStill = sum(v(:, 7) == 0); D.samples(i).nInPlace = sum(v(:, 7) == 3);
    end
    D.classUsed = struct('SwimPx', sw, 'StillPx', st);
    fprintf('\nClasses used: swimming > %g px in 1 s (dark) / %g px (light); still < %g px in 3 s\n', ...
            sw(1), sw(2), st);
    if sw(1) ~= sw(2)
        fprintf(['  NOTE: different swimming thresholds in dark and light - light/dark differences\n', ...
                 '        are then partly due to the definition. Use one value (e.g. ''SwimPx'', 8).\n']);
    end
end


function T = sensitivity(D, opt)
% Fraction of followed animals swimming / drifting / still in dark and light
% for a range of swimming thresholds (same threshold in both phases).
    [m1, m3, ph] = driftVectors(D);
    st = 4;
    if ~isempty(opt.StillPx), st = opt.StillPx;
    elseif isfield(D, 'options') && isfield(D.options, 'StillPx'), st = D.options.StillPx; end
    th = opt.Sensitivity(:)';
    T = struct('swimPx', num2cell(th), 'swimDark', [], 'swimLight', [], 'driftDark', [], ...
               'driftLight', [], 'stillDark', [], 'stillLight', []);
    fprintf(['\nROBUSTNESS: same swimming threshold in both phases (still < %g px in 3 s)\n', ...
             '   %8s %18s %18s %18s\n'], st, 'px/s', 'swimming D / L', 'drifting D / L', 'still D / L');
    for j = 1:numel(th)
        sw = m1 > th(j); sti = ~sw & m3 < st; dr = ~sw & ~sti;
        f = @(x, q) mean(x(ph == q));
        T(j).swimDark = f(sw, 0); T(j).swimLight = f(sw, 1);
        T(j).driftDark = f(dr, 0); T(j).driftLight = f(dr, 1);
        T(j).stillDark = f(sti, 0); T(j).stillLight = f(sti, 1);
        fprintf('   %8g %8.0f%% / %3.0f%% %8.0f%% / %3.0f%% %8.0f%% / %3.0f%%\n', th(j), ...
                100 * T(j).swimDark, 100 * T(j).swimLight, 100 * T(j).driftDark, 100 * T(j).driftLight, ...
                100 * T(j).stillDark, 100 * T(j).stillLight);
    end
end


function d = segDist(Q, A, B)
% Distance of points Q (n x 2) to the line segment A-B.
    ab = B - A; L2 = sum(ab .^ 2);
    if L2 < eps
        d = hypot(Q(:, 1) - A(1), Q(:, 2) - A(2)); return
    end
    u = ((Q(:, 1) - A(1)) * ab(1) + (Q(:, 2) - A(2)) * ab(2)) / L2;
    u = min(max(u, 0), 1);
    d = hypot(Q(:, 1) - (A(1) + u * ab(1)), Q(:, 2) - (A(2) + u * ab(2)));
end


function M = activityRate(X)
% Per phase: fraction of animals present in each 20-px cell that are active
% (smoothed), i.e. how likely an animal at that place is to be active.
    cell_ = 20; M.cell = cell_;
    allP = cell2mat(X.all); actP = cell2mat(X.act);
    mx = max([allP(:); actP(:); 1]);
    nb = ceil(mx / cell_) + 1; M.nb = nb;
    phAll = cell2mat(cellfun(@(p, q) repmat(q, size(p, 1), 1), X.all, num2cell(X.phase), 'UniformOutput', false));
    phAct = cell2mat(cellfun(@(p, q) repmat(q, size(p, 1), 1), X.act, num2cell(X.phase), 'UniformOutput', false));
    k = [1 2 1; 2 4 2; 1 2 1] / 16;
    for q = [0 1]
        Na = cnt(allP(phAll == q, :), cell_, nb); Nk = cnt(actP(phAct == q, :), cell_, nb);
        Na = conv2(Na, k, 'same'); Nk = conv2(Nk, k, 'same');
        r = Nk ./ max(Na, eps);
        r(Na < 0.5) = sum(Nk(:)) / max(sum(Na(:)), eps);   % sparse cells: overall rate
        M.rate{q + 1} = r;
    end
end


function N = cnt(P, c, nb)
    N = zeros(nb, nb);
    if isempty(P), return; end
    ix = min(max(floor(P(:, 1) / c) + 1, 1), nb); iy = min(max(floor(P(:, 2) / c) + 1, 1), nb);
    N = accumarray([iy, ix], 1, [nb nb]);
end


function w = rateAt(M, P, q)
    ix = min(max(floor(P(:, 1) / M.cell) + 1, 1), M.nb); iy = min(max(floor(P(:, 2) / M.cell) + 1, 1), M.nb);
    r = M.rate{q + 1};
    w = r(sub2ind(size(r), iy, ix));
end


function C = eligible(P, F1, V1, f)
% Animals that could count as a 'second' animal: not within 30 px of the
% first animal and not along its own swimming path (same rule as for the
% observed second animal).
    if isempty(P), C = P; return; end
    d0 = hypot(P(:, 1) - F1(1), P(:, 2) - F1(2));
    ok = d0 > 30;
    if any(V1 ~= 0), ok = ok & segDist(P, F1, F1 + f * V1) > 30; end
    C = P(ok, :);
end


function seedRandom(sd)
% Reproducible random numbers with MATLAB's modern generator (the old
% rand('seed', ...) switches MATLAB into a legacy mode that breaks rng).
    if exist('rng', 'file') || exist('rng', 'builtin')
        rng(sd, 'twister');
    else
        rand('seed', sd); %#ok<RAND>   % Octave
    end
end


function [cls, m3, m1] = classifyMoves(v, swimPx, stillPx, inPlacePx)
% Same classes as groupActivity: 0 still, 1 drifting, 2 swimming, 3 in place.
    m1 = hypot(v(:, 3), v(:, 4)); m3 = hypot(v(:, 5), v(:, 6));
    m3(~isfinite(m3)) = 3 * m1(~isfinite(m3));
    if size(v, 2) >= 8 && ~isempty(inPlacePx)
        pth = v(:, 8);
        % swimming: far in 1 s, or a long fast path that also gets somewhere
        % (a swim with a turn)
        swim = (m1 > swimPx & m3 > 0.5 * swimPx) | ...
               (isfinite(pth) & pth > 3 * swimPx & m3 > swimPx);
        inPlace = ~swim & isfinite(pth) & pth > inPlacePx & m3 < 0.5 * pth & m3 < swimPx;
    else
        swim = m1 > swimPx; inPlace = false(size(m1));
    end
    still = ~swim & ~inPlace & m3 < stillPx;
    cls = zeros(size(m1));
    cls(~swim & ~inPlace & ~still) = 1; cls(swim) = 2; cls(inPlace) = 3;
end
