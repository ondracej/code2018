function P = nightProfile(files, startTimes, varargin)
%NIGHTPROFILE  Behaviour by hour after lights-off, pooled over nights.
%
%   P = nightProfile({'n1/drift.mat', 'n2/drift.mat'}, ...
%                    [datenum(2019,7,31,17,27,16), datenum(2019,8,1,21,42,0)], ...
%                    'LightsOff', '20:38:54', 'LightsOn', '09:14:00')
%
%   Input: drift.mat files from groupActivity(..., 'Drift', s) and, for each,
%   the clock time (datenum) of the first frame of its first video. If a
%   drift.mat already holds options.StartTime, give [] for it (or omit
%   startTimes altogether).
%
%   Every drift sample is placed on a 24-h axis that starts at lights-off:
%   0 ... darkness length = dark phase, then the light phase. Per hourly bin
%   it counts the followed animals per class (still, in place, drifting,
%   swimming) and reports the fractions per night and pooled.
%
%   Pooled = mean over nights (every night counts equally), with s.e.m.
%   over nights where at least 2 nights have that hour. Within the dark
%   phase, a trend test (Cochran-Armitage, pooled counts) asks whether the
%   still fraction changes across the night. Samples count animals, and the
%   same animals appear in many samples, so treat p-values as approximate;
%   the per-night columns show whether the pattern repeats.
%
%   The phase of each sample comes from the image (dark / light), so the
%   lights-off/on times only place the samples on the axis. Samples whose
%   image phase disagrees with the schedule (e.g. a few minutes around a
%   switch) are left out and counted.
%
%   Options
%     'LightsOff'   clock time, 'hh:mm:ss' or hours (default '20:38:54')
%     'LightsOn'    clock time, 'hh:mm:ss' or hours (default '09:14:00')
%     'BinH'        bin width in hours (default 1)
%     'Names'       labels for the nights (default: folder names)
%     'OutFolder'   default 'nightProfile_results'
%     'Plot'        default true

    p = inputParser;
    p.addParameter('LightsOff', '20:38:54');
    p.addParameter('LightsOn', '09:14:00');
    p.addParameter('BinH', 1);
    p.addParameter('Names', {});
    p.addParameter('OutFolder', 'nightProfile_results');
    p.addParameter('Plot', true);
    p.parse(varargin{:});
    opt = p.Results;
    if ischar(files), files = {files}; end
    if nargin < 2 || isempty(startTimes), startTimes = nan(1, numel(files)); end
    if ~exist(opt.OutFolder, 'dir'), mkdir(opt.OutFolder); end
    offH = clockH(opt.LightsOff); onH = clockH(opt.LightsOn);
    darkLen = mod(onH - offH, 24);
    edges = 0:opt.BinH:24; nb = numel(edges) - 1; mid = edges(1:end - 1) + opt.BinH / 2;
    nN = numel(files);
    cls = {'still', 'in place', 'drifting', 'swimming'}; code = [0 3 1 2];
    K = zeros(nN, nb, 4); N = zeros(nN, nb); nMismatch = zeros(1, nN);
    names = opt.Names;
    if isempty(names), names = cellfun(@folderName, files, 'UniformOutput', false); end
    for f = 1:nN
        tmp = load(files{f});
        if ~isfield(tmp, 'D'), error('nightProfile:input', '%s holds no drift results (D).', files{f}); end
        D = tmp.D;
        t0 = startTimes(min(f, numel(startTimes)));
        if isnan(t0)
            if isfield(D, 'options') && isfield(D.options, 'StartTime') && ~isempty(D.options.StartTime)
                t0 = D.options.StartTime;
            else
                error('nightProfile:start', 'No start time for %s: give it in startTimes.', files{f});
            end
        end
        for s = 1:numel(D.samples)
            e = D.samples(s);
            if isempty(e.vectors), continue; end
            h = mod(mod((t0 + e.t / 86400) * 24, 24) - offH, 24);   % hours after lights-off
            schedDark = h < darkLen;
            if schedDark ~= (e.phase == 0), nMismatch(f) = nMismatch(f) + 1; continue; end
            b = min(nb, floor(h / opt.BinH) + 1);
            c = e.vectors(:, 7);
            for k = 1:4, K(f, b, k) = K(f, b, k) + sum(c == code(k)); end
            N(f, b) = N(f, b) + numel(c);
        end
    end

    % ---- fractions per night and pooled ------------------------------------
    F = K ./ max(N, 1); F(repmat(N == 0, [1 1 4])) = NaN;
    mu = nan(nb, 4); se = nan(nb, 4); nNights = sum(N > 0, 1)';
    for b = 1:nb
        for k = 1:4
            v = F(:, b, k); v = v(isfinite(v));
            if ~isempty(v), mu(b, k) = mean(v); end
            if numel(v) >= 2, se(b, k) = std(v) / sqrt(numel(v)); end
        end
    end
    dark = mid < darkLen;
    fprintf('\nLights off %s, on %s (dark %.1f h). %d night(s).\n', hms(offH), hms(onH), darkLen, nN);
    if any(nMismatch)
        fprintf('Left out (image phase differs from the schedule, around the switches): %s samples\n', mat2str(nMismatch));
    end
    fprintf('\n   %-9s %-6s %8s %8s %8s %8s %8s %7s', 'hours', 'phase', 'still', 'inPlace', 'drift', 'swim', 'animals', 'nights');
    fprintf('   still per night\n');
    for b = 1:nb
        if nNights(b) == 0, continue; end
        fprintf('   %4.1f-%-4.1f %-6s %7.0f%% %7.0f%% %7.0f%% %7.0f%% %8d %7d   ', edges(b), edges(b + 1), ...
                ternary(dark(b), 'dark', 'light'), 100 * mu(b, 1), 100 * mu(b, 2), 100 * mu(b, 3), ...
                100 * mu(b, 4), sum(N(:, b)), nNights(b));
        fprintf('%5.0f', 100 * F(:, b, 1)); fprintf('\n');
    end
    % trend of the still fraction across the dark phase (pooled counts)
    db = find(dark & sum(N, 1) > 0);
    if numel(db) >= 3
        [z, pT] = trendTest(sum(K(:, db, 1), 1), sum(N(:, db), 1));
        fprintf('\n   Still fraction across the dark phase: trend z = %+.2f, p = %.2g (pooled counts, approximate)\n', z, pT);
        for f = 1:nN
            m = db(N(f, db) > 0);
            if numel(m) >= 3
                [zf, pf] = trendTest(K(f, m, 1), N(f, m));
                fprintf('     %-40s z = %+.2f, p = %.2g\n', names{f}, zf, pf);
            end
        end
        P.trend = struct('z', z, 'p', pT);
    end
    % light vs. last 3 h of the dark vs. first 3 h of the dark
    first3 = dark & mid < 3; last3 = dark & mid > darkLen - 3; light = ~dark;
    fprintf('\n   Still: first 3 h of dark %.0f%%, last 3 h of dark %.0f%%, light %.0f%% (pooled counts)\n', ...
            100 * share(K, N, first3), 100 * share(K, N, last3), 100 * share(K, N, light));

    P.edges = edges; P.mid = mid; P.dark = dark; P.classes = cls;
    P.counts = K; P.n = N; P.perNight = F; P.mean = mu; P.sem = se; P.names = names;
    P.lightsOff = offH; P.lightsOn = onH; P.darkHours = darkLen;
    save(fullfile(opt.OutFolder, 'nightProfile.mat'), 'P');
    writeCsv(P, fullfile(opt.OutFolder, 'nightProfile.csv'));
    fprintf('\nSaved to %s\n', opt.OutFolder);
    if opt.Plot, plotProfile(P); end
end


% =========================================================================
function h = clockH(x)
    if ischar(x) || isstring(x)
        v = sscanf(char(x), '%d:%d:%d');
        v(end + 1:3) = 0; h = v(1) + v(2) / 60 + v(3) / 3600;
    else
        h = x;
    end
end


function s = hms(h)
    s = sprintf('%02d:%02d', floor(h), round(mod(h, 1) * 60));
end


function v = share(K, N, m)
    v = sum(sum(K(:, m, 1))) / max(sum(sum(N(:, m))), 1);
end


function [z, p] = trendTest(k, n)
% Cochran-Armitage trend test, scores 0, 1, 2, ...
    k = k(:); n = n(:); x = (0:numel(k) - 1)';
    pp = sum(k) / sum(n);
    T = sum(x .* (k - n * pp));
    V = pp * (1 - pp) * (sum(n .* x .^ 2) - sum(n .* x) ^ 2 / sum(n));
    if V <= 0, z = 0; p = 1; return; end
    z = T / sqrt(V); p = erfc(abs(z) / sqrt(2));
end


function plotProfile(P)
    figure('Color', 'w', 'Name', 'Night profile', 'Position', [80 80 900 650]);
    cols = [0.2 0.2 0.2; 0.3 0.65 0.3; 0.2 0.45 0.8; 0.85 0.2 0.2];
    subplot(2, 1, 1); hold on
    yl = [0 1];
    patch([0 P.darkHours P.darkHours 0], [yl(1) yl(1) yl(2) yl(2)], [0.88 0.88 0.92], 'EdgeColor', 'none');
    for f = 1:size(P.perNight, 1)
        plot(P.mid, P.perNight(f, :, 1), '-', 'Color', [0.65 0.65 0.65]);
    end
    ok = isfinite(P.mean(:, 1))';
    errorbar(P.mid(ok), P.mean(ok, 1), zeroNaN(P.sem(ok, 1)), 'k-o', 'LineWidth', 1.5, 'MarkerFaceColor', 'k');
    ylim(yl); xlim([0 24]); ylabel('Fraction still');
    title('Still animals by hour after lights-off (grey: single nights; black: mean \pm s.e.m.)');
    subplot(2, 1, 2); hold on
    patch([0 P.darkHours P.darkHours 0], [0 0 1 1], [0.88 0.88 0.92], 'EdgeColor', 'none');
    h = gobjects(1, 4);
    for k = 1:4
        h(k) = plot(P.mid, P.mean(:, k), '-o', 'Color', cols(k, :), 'LineWidth', 1.3, 'MarkerFaceColor', cols(k, :));
    end
    ylim([0 1]); xlim([0 24]); xlabel('Hours after lights-off (shaded = dark)'); ylabel('Fraction of animals');
    legend(h, P.classes, 'Location', 'eastoutside');
end


function x = zeroNaN(x)
    x(~isfinite(x)) = 0;
end


function writeCsv(P, f)
    fid = fopen(f, 'w');
    fprintf(fid, 'hourFrom,hourTo,phase,still,inPlace,drifting,swimming,animals,nights\n');
    for b = 1:numel(P.mid)
        if sum(P.n(:, b)) == 0, continue; end
        fprintf(fid, '%.2f,%.2f,%s,%.4f,%.4f,%.4f,%.4f,%d,%d\n', P.edges(b), P.edges(b + 1), ...
                ternary(P.dark(b), 'dark', 'light'), P.mean(b, :), sum(P.n(:, b)), sum(P.n(:, b) > 0));
    end
    fclose(fid);
end


function n = folderName(f)
    [d, ~] = fileparts(f); [~, n] = fileparts(d);
    if isempty(n), n = f; end
end


function out = ternary(c, a, b)
    if c, out = a; else, out = b; end
end
