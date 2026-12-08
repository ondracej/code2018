function S = sleapStates(As, varargin)
%SLEAPSTATES  Behavioural states from identity-tracked SLEAP data, and the
%posture of resting animals.
%
%   S = sleapStates({A1, A2x}, 'Names', {'11-09', '19-17'}, 'K', 5, ...
%                   'OutFile', [d61 'sleap_states.xlsx'])
%
%   Features per animal, every SLEAP frame, smoothed over 'SmoothS' s:
%     speed      body speed over +-1 s (mm/s, log in the clustering)
%     turn       change of body heading (gut -> tectum), deg/s
%     length     projected tectum-gut length / the animal's own 95th
%                percentile: 1 = lying flat in the image plane, < 1 = body
%                tilted (head up or down) or bent
%     eyes       projected eye distance / its own 95th percentile (roll)
%     wall       distance from the arena edge (mm; edge = 99.5th percentile
%                of the distance from the centre of all positions)
%     nearest    distance to the nearest other animal (mm, log)
%   1. STATES: k-means (k-means++ start, 'Restarts') on z-scored features,
%      'K' states (or 'K', [3 4 5 6 7] to print the fit for each and use
%      'K' = the first). Per state: mean features, share of time in dark and
%      light, share inside rest bouts, median dwell time; transitions between
%      states (1-s steps); per animal x phase occupancy and sign tests
%      dark vs light.
%   2. REST POSTURE: projected length and eye distance by time already spent
%      in the rest bout (0-5, 5-15, 15-30, > 30 s), dark and light: a posture
%      that develops as rest deepens would be a further sleep-like sign.
%   States are descriptive; they depend on K and on the features chosen.
    p = inputParser;
    p.addParameter('Names', {});
    p.addParameter('K', 5);
    p.addParameter('Restarts', 5);
    p.addParameter('SmoothS', 2);
    p.addParameter('MaxFit', 60000);
    p.addParameter('MinBoutS', 3);
    p.addParameter('OutFile', '');
    p.addParameter('Plot', true);
    p.parse(varargin{:}); opt = p.Results;
    if ~iscell(As), As = {As}; end
    rng(1);
    phN = {'dark', 'light'};
    F = []; meta = struct('animal', {{}}, 'phase', [], 'inBout', [], 'age', [], 'seg', []);
    for s = 1:numel(As)
        A = As{s}; pxmm = A.pxPerMm; thr = A.restSpeedPx;
        if ~isfield(A.blocks, 'N')
            error('sleapStates:nodes', ['A has no body points: rerun sleapIndividuals with the updated version ', ...
                  '(it now keeps tectum, gut and eye positions in A.blocks.N).']);
        end
        for b = 1:numel(A.blocks)
            t = A.blocks(b).t(:); X = A.blocks(b).X; Y = A.blocks(b).Y; lab = A.blocks(b).labels;
            if numel(t) < 100 || isempty(A.blocks(b).N), continue; end
            n = numel(t); nA = size(X, 2); dtm = median(diff(t)); w = max(1, round(opt.SmoothS / dtm));
            ph = interp1(A.phaseT, double(A.phaseV), t, 'nearest', 'extrap');
            spd = speed2s(t, X, Y);
            cx = median(X(isfinite(X))); cy = median(Y(isfinite(Y)));
            rr = hypot(X - cx, Y - cy); edge = prctile_(rr(isfinite(rr)), 99.5);
            gap = [true; diff(t) > 3 * dtm]; seg = cumsum(gap);
            for i = 1:nA
                Q = A.blocks(b).N(:, :, i);              % n x 8: tectum xy, gut xy, left eye xy, right eye xy
                hx = Q(:, 1) - Q(:, 3); hy = Q(:, 2) - Q(:, 4);
                len = hypot(hx, hy); eyes = hypot(Q(:, 5) - Q(:, 7), Q(:, 6) - Q(:, 8));
                head = atan2(hy, hx);
                dh = [NaN; abs(angle(exp(1i * diff(head))))] ./ [NaN; diff(t)] * 180 / pi;
                L95 = prctile_(len(isfinite(len)), 95); E95 = prctile_(eyes(isfinite(eyes)), 95);
                nn = inf(n, 1);
                for j = 1:nA
                    if j ~= i, nn = min(nn, hypot(X(:, i) - X(:, j), Y(:, i) - Y(:, j))); end
                end
                nn(~isfinite(nn)) = NaN;
                f = [log(max(spd(:, i), 0.05 * pxmm) / pxmm), smoothNaN(dh, w), smoothNaN(len / L95, w), ...
                     smoothNaN(eyes / E95, w), (edge - rr(:, i)) / pxmm, log(nn / pxmm)];
                rest = spd(:, i) < thr & isfinite(spd(:, i));
                [inB, age] = boutAge(rest, gap, t, opt.MinBoutS);
                ok = all(isfinite(f), 2);
                F = [F; f(ok, :)]; %#ok<AGROW>
                meta.animal = [meta.animal; repmat(lab(i), sum(ok), 1)];
                meta.phase = [meta.phase; ph(ok)];
                meta.inBout = [meta.inBout; inB(ok)];
                meta.age = [meta.age; age(ok)];
                meta.seg = [meta.seg; s * 1e9 + b * 1e7 + seg(ok) * 100 + i];
            end
        end
    end
    fn = {'logSpeed', 'turnDegS', 'lengthRel', 'eyesRel', 'wallMm', 'logNearestMm'};
    if isempty(F), error('sleapStates:none', 'No body points found (tectum, gut, left eye, right eye).'); end
    mu = mean(F); sd = std(F); Z = (F - mu) ./ sd;
    fit = randperm(size(Z, 1), min(opt.MaxFit, size(Z, 1)));
    Ks = opt.K;
    best = [];
    for K = Ks
        [C, sse] = kmeansPP(Z(fit, :), K, opt.Restarts);
        fprintf('K = %d: within-state spread %.3f of total\n', K, sse / sum(sum(Z(fit, :) .^ 2)));
        if isempty(best), best = C; end
    end
    C = best; K = size(C, 1);
    d2 = zeros(size(Z, 1), K);
    for k = 1:K, d2(:, k) = sum((Z - C(k, :)) .^ 2, 2); end
    [~, st] = min(d2, [], 2);
    % order states by speed (1 = slowest)
    cen = C .* sd + mu; [~, o] = sort(cen(:, 1)); inv(o) = 1:K; st = inv(st)'; cen = cen(o, :);
    % ---- state table ---------------------------------------------------------------------------
    rows = {};
    for k = 1:K
        m = st == k;
        dw = dwell(st, meta.seg, k);
        rows(end + 1, :) = {k, exp(cen(k, 1)), cen(k, 2), cen(k, 3), cen(k, 4), cen(k, 5), exp(cen(k, 6)), ...
            100 * mean(m(meta.phase == 0)), 100 * mean(m(meta.phase == 1)), 100 * mean(meta.inBout(m)), median(dw)}; %#ok<AGROW>
    end
    TS = cell2table(rows, 'VariableNames', {'state', 'speedMmS', 'turnDegS', 'lengthRel', 'eyesRel', 'wallMm', ...
                    'nearestMm', 'pctOfDark', 'pctOfLight', 'pctInRestBouts', 'medianDwellSamples'});
    % transitions (next sample in the same segment)
    Tm = zeros(K);
    sameNext = [meta.seg(2:end) == meta.seg(1:end - 1); false];
    for k = find(sameNext)', Tm(st(k), st(k + 1)) = Tm(st(k), st(k + 1)) + 1; end
    Tm = Tm ./ sum(Tm, 2);
    % per animal x phase occupancy, dark vs light
    an = unique(meta.animal); occ = nan(numel(an), K, 2);
    for a = 1:numel(an)
        for q = 0:1
            m = strcmp(meta.animal, an{a}) & meta.phase == q;
            if sum(m) > 100, occ(a, :, q + 1) = arrayfun(@(k) 100 * mean(st(m) == k), 1:K); end
        end
    end
    rowsC = {};
    for k = 1:K
        d = occ(:, k, 1) - occ(:, k, 2); ok = isfinite(d);
        rowsC(end + 1, :) = {k, mean(occ(ok, k, 1)), mean(occ(ok, k, 2)), sum(d(ok) > 0), sum(ok), signTest(d(ok))}; %#ok<AGROW>
    end
    TC = cell2table(rowsC, 'VariableNames', {'state', 'pctDark', 'pctLight', 'animalsHigherInDark', 'animals', 'pSign'});
    % ---- rest posture by time in the bout ------------------------------------------------------
    ages = [0 5 15 30 Inf]; rowsP = {};
    for q = 0:1
        for a = 1:numel(ages) - 1
            m = meta.inBout & meta.phase == q & meta.age >= ages(a) & meta.age < ages(a + 1);
            if sum(m) < 50, continue; end
            rowsP(end + 1, :) = {phN{q + 1}, sprintf('%g-%g', ages(a), ages(a + 1)), sum(m), median(F(m, 3)), ...
                prctile_(F(m, 3), 25), median(F(m, 4)), median(F(m, 5)), median(exp(F(m, 6)))}; %#ok<AGROW>
        end
        m = ~meta.inBout & meta.phase == q;
        rowsP(end + 1, :) = {phN{q + 1}, 'not resting', sum(m), median(F(m, 3)), prctile_(F(m, 3), 25), ...
                             median(F(m, 4)), median(F(m, 5)), median(exp(F(m, 6)))}; %#ok<AGROW>
    end
    TP = cell2table(rowsP, 'VariableNames', {'phase', 'timeInBoutS', 'samples', 'lengthRelMedian', 'lengthRel25pct', ...
                    'eyesRelMedian', 'wallMm', 'nearestMm'});
    fprintf('\n=== STATES (k-means, K = %d; ordered by speed) ===\n', K); disp(TS)
    fprintf('Transitions (row = state now, column = next sample):\n'); disp(round(100 * Tm) / 100)
    fprintf('Occupancy per animal, dark vs light (mean %%; sign test):\n'); disp(TC)
    fprintf(['\n=== REST POSTURE by time already spent in the bout ===\n', ...
             '  lengthRel < 1 = body shorter in the image than when lying flat (tilted or bent)\n']); disp(TP)
    S.states = TS; S.transitions = Tm; S.darkVsLight = TC; S.posture = TP; S.labels = st; S.features = F;
    S.featureNames = fn; S.meta = meta; S.centres = cen;
    if ~isempty(opt.OutFile)
        try
            writetable(TS, opt.OutFile, 'Sheet', 'states');
            writetable(array2table(Tm), opt.OutFile, 'Sheet', 'transitions');
            writetable(TC, opt.OutFile, 'Sheet', 'dark vs light');
            writetable(TP, opt.OutFile, 'Sheet', 'rest posture');
            fprintf('Saved %s\n', opt.OutFile);
        catch err, fprintf('Could not save: %s\n', err.message);
        end
    end
    if opt.Plot
        figure('Color', 'w', 'Name', 'States', 'Position', [100 100 1100 380]);
        subplot(1, 3, 1);
        sub = randperm(size(F, 1), min(20000, size(F, 1)));
        scatter(exp(F(sub, 1)), F(sub, 3), 3, st(sub), 'filled'); set(gca, 'XScale', 'log');
        xlabel('speed (mm/s)'); ylabel('projected length / flat'); title('States'); colorbar
        subplot(1, 3, 2); imagesc(Tm); axis square; colorbar; xlabel('next'); ylabel('now'); title('Transitions');
        subplot(1, 3, 3); hold on
        for q = 1:2
            m = strcmp(TP.phase, phN{q}) & ~strcmp(TP.timeInBoutS, 'not resting');
            plot(1:sum(m), TP.lengthRelMedian(m), '-o', 'LineWidth', 1.5);
        end
        set(gca, 'XTick', 1:4, 'XTickLabel', {'0-5', '5-15', '15-30', '>30'}); xlabel('time in rest bout (s)');
        ylabel('projected length / flat'); legend(phN, 'Box', 'off'); title('Posture during rest');
    end
end


% =========================================================================
function [inB, age] = boutAge(rest, gap, t, minS)
    n = numel(rest); inB = false(n, 1); age = nan(n, 1); k = 1; dtm = median(diff(t));
    while k <= n
        if ~rest(k), k = k + 1; continue; end
        e = k;
        while e < n && rest(e + 1) && ~gap(e + 1), e = e + 1; end
        if t(e) - t(k) + dtm >= minS, inB(k:e) = true; age(k:e) = t(k:e) - t(k); end
        k = e + 1;
    end
end

function d = dwell(st, seg, k)
    m = st(:) == k; d = [];
    edges = diff([false; m & true; false]);
    s0 = find(edges == 1); e0 = find(edges == -1) - 1;
    for q = 1:numel(s0)
        if seg(s0(q)) == seg(e0(q)), d(end + 1) = e0(q) - s0(q) + 1; end %#ok<AGROW>
    end
    if isempty(d), d = NaN; end
end

function [C, sse] = kmeansPP(Z, K, R)
    best = Inf;
    for r = 1:R
        n = size(Z, 1); C = Z(randi(n), :);
        for k = 2:K
            d = min(pdist2_(Z, C), [], 2); c = cumsum(d / sum(d));
            C(k, :) = Z(find(c >= rand, 1), :);
        end
        for it = 1:100
            [dm, lab] = min(pdist2_(Z, C), [], 2);
            Cn = C;
            for k = 1:K
                if any(lab == k), Cn(k, :) = mean(Z(lab == k, :), 1); end
            end
            if max(abs(Cn(:) - C(:))) < 1e-6, C = Cn; break; end
            C = Cn;
        end
        s = sum(dm);
        if s < best, best = s; Cb = C; end
    end
    C = Cb; sse = best;
end

function D = pdist2_(Z, C)
    D = zeros(size(Z, 1), size(C, 1));
    for k = 1:size(C, 1), D(:, k) = sum((Z - C(k, :)) .^ 2, 2); end
end

function y = smoothNaN(x, w)
    ok = isfinite(x); x0 = x; x0(~ok) = 0;
    k = ones(w, 1);
    y = conv(x0, k, 'same') ./ conv(double(ok), k, 'same');
    y(~ok) = NaN;
end

function q = prctile_(x, p)
    x = sort(x(:)); if isempty(x), q = NaN; return; end
    q = interp1(linspace(0, 100, numel(x)), x, p);
end

function p = signTest(d)
    d = d(d ~= 0 & isfinite(d)); n = numel(d);
    if n == 0, p = NaN; return; end
    k = min(sum(d > 0), sum(d < 0));
    p = min(1, 2 * sum(arrayfun(@(i) nchoosek(n, i), 0:k)) / 2 ^ n);
end

function spd = speed2s(t, X, Y)
    n = numel(t); spd = nan(size(X));
    lo = zeros(n, 1); hi = lo; j = 1;
    for i = 1:n
        while t(i) - t(j) > 1, j = j + 1; end
        lo(i) = j;
    end
    j = n;
    for i = n:-1:1
        while t(j) - t(i) > 1, j = j - 1; end
        hi(i) = j;
    end
    span = t(hi) - t(lo);
    ok = span >= 1.5 & span <= 2.5;
    d = hypot(X(hi, :) - X(lo, :), Y(hi, :) - Y(lo, :));
    spd(ok, :) = d(ok, :) ./ span(ok);
end
