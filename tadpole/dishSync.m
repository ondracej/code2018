function R = dishSync(folderA, folderB, varargin)
%DISHSYNC  Two dishes filmed with the same camera at the same time: is
%activity coupled WITHIN a dish (animals affect each other) or BETWEEN
%dishes (a shared outside cause: vibration, light, room)?
%
%   R = dishSync('G:\...\Results\20-A_20190628_17-04', 'G:\...\Results\20-B_20190628_17-04')
%   R = dishSync(folderA, folderB, 'Measure', 'swim', 'OutFile', 'dish_sync.xlsx')
%
%   Uses the 30-s samples of each dish's drift.mat (runSessions). Per
%   sample: fraction of followed animals that are still (or swimming).
%   Slow trends are removed with a running mean over 'SmoothMin' minutes.
%   WITHIN a dish: dispersion = variance of the still count across samples
%      / variance expected if animals were independent (binomial with the
%      running-mean probability). 1 = independent; > 1 = animals tend to be
%      still (or active) together. Null: the same ratio for counts drawn
%      as independent animals ('NSim' times), which also gives a p-value.
%   BETWEEN dishes: correlation of the detrended fractions of the two
%      dishes at the same time, against one dish shifted by 5-30 min.
%   Interpretation: within > 1 with no between-dish correlation = coupling
%   inside the group; both = (also) a shared outside influence.
    p = inputParser;
    p.addParameter('Measure', 'still');
    p.addParameter('SmoothMin', 10);
    p.addParameter('NSim', 1000);
    p.addParameter('NShuffle', 1000);
    p.addParameter('ShiftMinS', 300);
    p.addParameter('ShiftMaxS', 1800);
    p.addParameter('MinAnimals', 5);
    p.addParameter('OutFile', '');
    p.parse(varargin{:}); opt = p.Results;
    rng(1);
    [ta, xa, na] = load1(folderA, opt.Measure);
    [tb, xb, nb] = load1(folderB, opt.Measure);
    dt = median(diff(ta));
    w = max(3, round(opt.SmoothMin * 60 / dt));
    rows = {};
    pa = []; pb = [];
    for d = 1:2
        if d == 1, t = ta; x = xa; n = na; nm = folderA; else, t = tb; x = xb; n = nb; nm = folderB; end
        ok = n >= opt.MinAnimals;
        f = nan(size(x)); f(ok) = x(ok) ./ n(ok);
        pm = runMean(f, w);
        e = (x - n .* pm); v = n .* pm .* (1 - pm);
        m = ok & isfinite(e) & v > 0;
        disp_ = sum(e(m) .^ 2) / sum(v(m));
        sim = zeros(1, opt.NSim);
        for s = 1:opt.NSim
            xs = binorand(n(m), pm(m));
            sim(s) = sum((xs - n(m) .* pm(m)) .^ 2) / sum(v(m));
        end
        [~, s0] = fileparts(regexprep(nm, '[\\/]$', ''));
        rows(end + 1, :) = {s0, sum(m), mean(n(m)), mean(f(m)), disp_, median(sim), mean(sim >= disp_)}; %#ok<AGROW>
        r = f - pm; r(~m) = NaN;
        if d == 1, pa = r; else, pb = r; end
    end
    TW = cell2table(rows, 'VariableNames', {'dish', 'samples', 'meanAnimalsFollowed', ['mean_' opt.Measure], ...
                    'dispersion', 'dispersionIndependent', 'p'});
    % between dishes: same sample times
    [tc, ia, ib] = intersect(round(ta), round(tb));
    ra = pa(ia); rb = pb(ib);
    ok = isfinite(ra) & isfinite(rb);
    r0 = corrNaN(ra, rb);
    minSh = round(opt.ShiftMinS / dt); maxSh = round(opt.ShiftMaxS / dt);
    nul = nan(1, opt.NShuffle);
    if sum(ok) > 2 * maxSh + 10
        for s = 1:opt.NShuffle
            sh = (2 * (rand < 0.5) - 1) * (minSh + randi(max(1, maxSh - minSh)));
            nul(s) = corrNaN(ra, circshift(rb, sh));
        end
    end
    pr = mean(abs(nul) >= abs(r0));
    fprintf('\n=== %s: WITHIN each dish (dispersion; 1 = independent animals) ===\n', upper(opt.Measure));
    disp(TW)
    fprintf('=== BETWEEN dishes (detrended %s fraction, same 30-s samples) ===\n', opt.Measure);
    fprintf('  r = %.3f over %d samples; shifted 5-30 min: median %.3f, 95%% range %.3f to %.3f; p = %.3g\n', ...
            r0, sum(ok), pct(nul, 50), pct(nul, 2.5), pct(nul, 97.5), pr);
    R.within = TW; R.between = table(r0, sum(ok), pct(nul, 50), pct(nul, 2.5), pct(nul, 97.5), pr, ...
        'VariableNames', {'r', 'samples', 'nullMedian', 'null2p5', 'null97p5', 'p'});
    R.residuals = table(tc(:), ra(:), rb(:), 'VariableNames', {'tS', 'dishA', 'dishB'});
    if ~isempty(opt.OutFile)
        try
            writetable(TW, opt.OutFile, 'Sheet', ['within ' opt.Measure]);
            writetable(R.between, opt.OutFile, 'Sheet', ['between ' opt.Measure]);
            fprintf('Saved %s\n', opt.OutFile);
        catch err, fprintf('Could not save: %s\n', err.message);
        end
    end
    figure('Color', 'w', 'Name', ['dishSync ' opt.Measure]);
    subplot(2, 1, 1); plot(tc / 3600, ra, '-', tc / 3600, rb, '-'); xlabel('h'); ylabel(['detrended ' opt.Measure]);
    legend({'dish A', 'dish B'}, 'Box', 'off'); title(sprintf('Between dishes r = %.2f (p = %.2g)', r0, pr));
    subplot(2, 1, 2); histogram(nul, 40); hold on; xline(r0, 'r', 'LineWidth', 1.5); xlabel('r, one dish shifted 5-30 min');
end


function [t, x, n] = load1(folder, measure)
    L = load(fullfile(folder, 'drift.mat')); S = L.D.samples;
    t = [S.t]'; n = [S.n]';
    switch lower(measure)
        case 'still', x = [S.nStill]';
        case 'swim', x = [S.nSwim]';
        otherwise, error('dishSync:measure', 'Measure is still or swim.');
    end
    [t, o] = sort(t); x = x(o); n = n(o);
end

function m = runMean(f, w)
    m = nan(size(f)); h = floor(w / 2);
    for i = 1:numel(f)
        v = f(max(1, i - h):min(end, i + h)); v = v(isfinite(v));
        if numel(v) >= 3, m(i) = mean(v); end
    end
end

function x = binorand(n, p)
    x = zeros(size(n));
    for i = 1:numel(n), x(i) = sum(rand(n(i), 1) < p(i)); end
end

function r = corrNaN(a, b)
    ok = isfinite(a) & isfinite(b);
    if sum(ok) < 10, r = NaN; return; end
    c = corrcoef(a(ok), b(ok)); r = c(1, 2);
end

function q = pct(x, p)
    x = sort(x(isfinite(x)));
    if isempty(x), q = NaN; return; end
    q = interp1(linspace(0, 100, numel(x)), x, p);
end
