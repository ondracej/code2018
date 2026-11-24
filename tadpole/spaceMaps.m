function M = spaceMaps(files, varargin)
%SPACEMAPS  Where the animals are in the dish, dark vs. light.
%
%   M = spaceMaps('analysis_night1/drift.mat')
%   M = spaceMaps({'n1/drift.mat', 'n2/drift.mat'}, 'Background', 'video_002.avi')
%
%   Input: drift.mat from groupActivity(..., 'Drift', s). Every drift sample
%   holds the position and movement class of every followed animal. This
%   function counts positions on a grid over the dish, per phase and per
%   class, and plots occupancy maps.
%
%   Positions are expressed relative to the dish (centre 0, rim 1), so
%   recordings with slightly different camera positions can be pooled. Use
%   'Rotate' (degrees, one value per file) to bring the speaker to the same
%   side if it was placed differently.
%
%   Maps (each normalised to 1 = what an even spread over the dish would give):
%     all       every followed animal
%     resting   class still (no movement in 3 s)
%     active    swimming, moving in place or drifting
%   plus the dark/light ratio (log2: + = more in the dark) and a radial
%   profile (density vs. distance from the centre, corrected for the larger
%   area of the outer rings).
%
%   Numbers per recording and phase: fraction of animals near the wall
%   (r > 'WallR'), mean distance from the centre, and the same for resting
%   animals only. Dark vs. light is compared per recording (each recording
%   = one value), not per detection.
%
%   Options
%     'Bins'        grid cells across the dish diameter (default 30)
%     'Smooth'      Gaussian smoothing in grid cells (default 1; 0 = none)
%     'WallR'       relative radius counted as "at the wall" (default 0.8)
%     'MinCount'    min. detections per cell for the dark/light ratio (default 5)
%     'Rotate'      degrees per file (default 0)
%     'Weight'      'file' (default: every recording counts equally) or
%                   'detection' (recordings with more detections count more)
%     'Background'  image, or a video file: the brightest of 20 frames is
%                   drawn under the maps for orientation, aligned with the
%                   dish of the first file
%     'Phases'      which to show, default {'dark','light'}
%     'OutFolder'   default 'spaceMaps_results'
%     'Plot'        default true
%
%   Caution: fixed false detections (reflections at the rim, the speaker
%   edge) show up as small, very dense spots, mostly in the 'resting' map.
%   Check suspicious hotspots in the example strips before interpreting them.

    p = inputParser;
    p.addParameter('Bins', 30);
    p.addParameter('Smooth', 1);
    p.addParameter('WallR', 0.8);
    p.addParameter('MinCount', 5);
    p.addParameter('Rotate', []);
    p.addParameter('Weight', 'file');
    p.addParameter('Background', []);
    p.addParameter('Phases', {'dark', 'light'});
    p.addParameter('OutFolder', 'spaceMaps_results');
    p.addParameter('Plot', true);
    p.parse(varargin{:});
    opt = p.Results;
    if ischar(files), files = {files}; end
    if ~exist(opt.OutFolder, 'dir'), mkdir(opt.OutFolder); end
    rot = opt.Rotate; if isempty(rot), rot = zeros(1, numel(files)); end
    if isscalar(rot), rot = repmat(rot, 1, numel(files)); end

    nb = opt.Bins;
    edges = linspace(-1, 1, nb + 1); ctr = (edges(1:end - 1) + edges(2:end)) / 2;
    [GX, GY] = meshgrid(ctr, ctr);
    inDish = hypot(GX, GY) <= 1;
    classes = {'all', 'resting', 'active'};
    phNames = {'dark', 'light'};
    rEdges = linspace(0, 1, 11);

    C = zeros(nb, nb, 2, 3, numel(files));           % counts: y, x, phase, class, file
    RP = zeros(numel(rEdges) - 1, 2, 3, numel(files));% radial counts
    T = struct('file', {}, 'phase', {}, 'n', {}, 'fracWall', {}, 'meanR', {}, ...
               'nRest', {}, 'fracWallRest', {}, 'meanRRest', {});
    for f = 1:numel(files)
        tmp = load(files{f});
        if ~isfield(tmp, 'D'), error('spaceMaps:input', '%s holds no drift results (D).', files{f}); end
        D = tmp.D;
        roi = D.roi;
        if f == 1, roi1 = roi; end
        a = rot(f) * pi / 180;
        X = []; Y = []; K = []; PH = [];
        for s = 1:numel(D.samples)
            v = D.samples(s).vectors;
            if isempty(v), continue; end
            u = (v(:, 1) - roi(1)) / roi(3); w = (v(:, 2) - roi(2)) / roi(3);
            X = [X; cos(a) * u - sin(a) * w]; Y = [Y; sin(a) * u + cos(a) * w]; %#ok<AGROW>
            K = [K; v(:, 7)]; PH = [PH; repmat(D.samples(s).phase, size(v, 1), 1)]; %#ok<AGROW>
        end
        R = hypot(X, Y);
        for q = [0 1]
            for c = 1:3
                m = PH == q & R <= 1 & classMask(K, c);
                C(:, :, q + 1, c, f) = hist2(Y(m), X(m), edges);
                RP(:, q + 1, c, f) = histc_(R(m), rEdges);
            end
            m = PH == q & R <= 1; mr = m & K == 0;
            T(end + 1) = struct('file', files{f}, 'phase', phNames{q + 1}, 'n', sum(m), ...
                'fracWall', mean(R(m) > opt.WallR), 'meanR', mean(R(m)), 'nRest', sum(mr), ...
                'fracWallRest', mean(R(mr) > opt.WallR), 'meanRRest', mean(R(mr))); %#ok<AGROW>
        end
    end

    % ---- pooled maps (normalised: 1 = even spread over the dish) -------------
    cellArea = inDish / sum(inDish(:));               % share of the dish per cell
    Map = nan(nb, nb, 2, 3); Cnt = zeros(nb, nb, 2, 3);
    for q = 1:2
        for c = 1:3
            Cf = squeeze(C(:, :, q, c, :));
            if numel(files) == 1, Cf = reshape(Cf, nb, nb, 1); end
            tot = sum(sum(Cf, 1), 2);
            if strcmpi(opt.Weight, 'file')
                use = tot > 0;
                P = Cf(:, :, use) ./ tot(:, :, use);
                P = mean(P, 3);
            else
                P = sum(Cf, 3) / max(sum(tot), 1);
            end
            Cnt(:, :, q, c) = sum(Cf, 3);
            if ~any(tot > 0), continue; end
            P = smoothMap(P, opt.Smooth, inDish);
            P = P ./ max(cellArea, eps); P(~inDish) = NaN;
            Map(:, :, q, c) = P;
        end
    end
    % dark / light ratio (all animals and resting), only where both have data
    Ratio = nan(nb, nb, 3);
    for c = 1:3
        ok = inDish & smoothMap(Cnt(:, :, 1, c), opt.Smooth, inDish) >= opt.MinCount & ...
             smoothMap(Cnt(:, :, 2, c), opt.Smooth, inDish) >= opt.MinCount;
        r = log2(Map(:, :, 1, c) ./ Map(:, :, 2, c)); r(~ok) = NaN;
        Ratio(:, :, c) = r;
    end
    % radial profile: density per ring, corrected for ring area (1 = even)
    ringArea = diff(rEdges .^ 2);
    Rad = nan(numel(ringArea), 2, 3);
    for q = 1:2
        for c = 1:3
            Rf = squeeze(RP(:, q, c, :)); if numel(files) == 1, Rf = Rf(:); end
            tot = sum(Rf, 1);
            if ~any(tot > 0), continue; end
            Rad(:, q, c) = mean(Rf(:, tot > 0) ./ tot(tot > 0), 2) ./ ringArea(:);
        end
    end

    % ---- numbers -------------------------------------------------------------
    fprintf('\nSPACE USE (r = distance from the dish centre, 1 = rim; wall = r > %.2g)\n', opt.WallR);
    fprintf('   %-38s %-5s %8s %10s %8s %10s %12s %8s\n', 'Recording', 'Phase', 'animals', ...
            'at wall', 'mean r', 'resting', 'rest at wall', 'mean r');
    for i = 1:numel(T)
        fprintf('   %-38s %-5s %8d %9.0f%% %8.2f %10d %11.0f%% %8.2f\n', shortName(T(i).file), ...
                T(i).phase, T(i).n, 100 * T(i).fracWall, T(i).meanR, T(i).nRest, ...
                100 * T(i).fracWallRest, T(i).meanRRest);
    end
    fprintf('   (an even spread over the dish would put %.0f%% at the wall)\n', 100 * (1 - opt.WallR ^ 2));
    if numel(files) >= 2
        dk = strcmp({T.phase}, 'dark'); lt = strcmp({T.phase}, 'light');
        dW = [T(dk).fracWall] - [T(lt).fracWall];
        dWr = [T(dk).fracWallRest] - [T(lt).fracWallRest];
        if any(isfinite(dW))
        fprintf(['   Dark minus light, per recording: at wall %+.0f%% (all), %+.0f%% (resting); ', ...
                 'same direction in %d / %d recordings (all)\n'], 100 * meanF(dW), 100 * meanF(dWr), ...
                sum(sign(dW) == sign(meanF(dW))), sum(isfinite(dW)));
        end
    end

    M.edges = edges; M.centres = ctr; M.inDish = inDish;
    M.map = Map; M.counts = Cnt; M.ratio = Ratio; M.radial = Rad; M.radialEdges = rEdges;
    M.roi = roi1; M.perRecording = T; M.classes = classes; M.phases = phNames; M.options = opt;
    M.mapDims = 'y, x, phase (dark, light), class (all, resting, active)';
    save(fullfile(opt.OutFolder, 'spaceMaps.mat'), 'M');
    writeTable(T, fullfile(opt.OutFolder, 'space_use.csv'));
    fprintf('Saved to %s\n', opt.OutFolder);
    if opt.Plot, plotMaps(M, opt, files); end
end


% =========================================================================
function m = classMask(K, c)
    switch c
        case 1, m = true(size(K));                  % all
        case 2, m = K == 0;                         % resting
        case 3, m = K > 0;                          % active: drift, swim, in place
    end
end


function H = hist2(y, x, edges)
    nb = numel(edges) - 1;
    H = zeros(nb);
    if isempty(x), return; end
    ix = min(nb, max(1, floor((x - edges(1)) / (edges(end) - edges(1)) * nb) + 1));
    iy = min(nb, max(1, floor((y - edges(1)) / (edges(end) - edges(1)) * nb) + 1));
    H = accumarray([iy(:), ix(:)], 1, [nb nb]);
end


function n = histc_(r, e)
    n = zeros(numel(e) - 1, 1);
    for k = 1:numel(e) - 1
        if k < numel(e) - 1, n(k) = sum(r >= e(k) & r < e(k + 1));
        else, n(k) = sum(r >= e(k) & r <= e(k + 1)); end
    end
end


function P = smoothMap(P, s, inDish)
% Gaussian smoothing inside the dish only (no leakage across the rim)
    if s <= 0, return; end
    h = ceil(3 * s); [kx, ky] = meshgrid(-h:h); g = exp(-(kx .^ 2 + ky .^ 2) / (2 * s ^ 2));
    P(~inDish) = 0;
    num = conv2(P, g, 'same'); den = conv2(double(inDish), g, 'same');
    P = num ./ max(den, eps) .* (sum(P(:)) / max(sum(sum(num ./ max(den, eps) .* inDish)), eps));
    P(~inDish) = 0;
end


function plotMaps(M, opt, files)
    bg = background(opt, M.roi);
    show = find(ismember({'dark', 'light'}, opt.Phases));
    titles = {'all animals', 'resting (still)', 'active'};
    figure('Color', 'w', 'Name', 'Space use', 'Position', [60 60 1200 760]);
    nr = numel(show) + 1;
    hi = max(prctile_(M.map(isfinite(M.map)), 98), 2);
    for i = 1:numel(show)
        q = show(i);
        for c = 1:3
            subplot(nr, 4, (i - 1) * 4 + c);
            drawMap(M, M.map(:, :, q, c), [0 hi], bg, parula(64));
            title(sprintf('%s: %s', M.phases{q}, titles{c}));
        end
        subplot(nr, 4, (i - 1) * 4 + 4);
        plot(M.radialEdges(1:end - 1) + diff(M.radialEdges) / 2, M.radial(:, q, 1), 'k-o', ...
             M.radialEdges(1:end - 1) + diff(M.radialEdges) / 2, M.radial(:, q, 2), 'b-o', 'LineWidth', 1.2);
        hold on; plot([0 1], [1 1], ':', 'Color', [0.5 0.5 0.5]);
        xlabel('Distance from centre (rim = 1)'); ylabel('Density (1 = even)');
        legend({'all', 'resting', 'even'}, 'Location', 'northwest'); title([M.phases{q} ': radial profile']);
    end
    cm = divergingMap(64);
    for c = 1:2
        subplot(nr, 4, (nr - 1) * 4 + c);
        drawMap(M, M.ratio(:, :, c), [-2 2], bg, cm);
        title(sprintf('dark / light, %s (log_2)', titles{c}));
    end
    subplot(nr, 4, (nr - 1) * 4 + 3); axis off
    text(0, 0.9, sprintf('%d recording(s)', numel(files)), 'FontWeight', 'bold');
    text(0, 0.7, 'maps: 1 = even spread over the dish');
    text(0, 0.55, 'ratio: red = more in the dark,');
    text(0, 0.42, 'blue = more in the light');
    text(0, 0.25, 'tiny very dense spots: check for');
    text(0, 0.12, 'fixed false detections');
end


function drawMap(M, A, cl, bg, cm)
    e = M.edges;
    if ~isempty(bg)
        imagesc([e(1) e(end)], [e(1) e(end)], bg); colormap(gca, gray); hold on
        h = imagesc([M.centres(1) M.centres(end)], [M.centres(1) M.centres(end)], A);
        set(h, 'AlphaData', 0.75 * isfinite(A));
    else
        h = imagesc([M.centres(1) M.centres(end)], [M.centres(1) M.centres(end)], A);
        set(h, 'AlphaData', isfinite(A)); hold on
    end
    colormap(gca, cm); caxis(cl); colorbar;
    t = linspace(0, 2 * pi, 200); plot(cos(t), sin(t), 'k-', 'LineWidth', 1);
    axis image; set(gca, 'YDir', 'reverse', 'XTick', [], 'YTick', []);
    xlim([-1.05 1.05]); ylim([-1.05 1.05]);
end


function bg = background(opt, roi)
    bg = [];
    if isempty(opt.Background), return; end
    if ischar(opt.Background)
        v = VideoReader(opt.Background);
        try, n = v.NumFrames; catch, n = v.NumberOfFrames; end
        best = -Inf;
        for i = round(linspace(1, n, 20))
            f = double(read(v, i)); f = f(:, :, 1);
            if mean(f(:)) > best, best = mean(f(:)); img = f; end
        end
    else
        img = double(opt.Background); img = img(:, :, 1);
    end
    [H, W] = size(img);
    [gx, gy] = meshgrid(linspace(-1.05, 1.05, 400));
    xs = roi(1) + gx * roi(3); ys = roi(2) + gy * roi(3);
    bg = interp2(1:W, (1:H)', img, xs, ys, 'linear', NaN);
    bg = (bg - min(bg(:))) / max(max(bg(:)) - min(bg(:)), eps);
end


function cm = divergingMap(n)
    h = n / 2; t = linspace(0, 1, h)';
    cm = [[t t ones(h, 1)]; [ones(h, 1) flipud(t) flipud(t)]];
    cm = 0.15 + 0.85 * cm;
end


function writeTable(T, f)
    fid = fopen(f, 'w');
    fprintf(fid, 'recording,phase,animals,fracWall,meanR,resting,fracWallResting,meanRResting\n');
    for i = 1:numel(T)
        fprintf(fid, '%s,%s,%d,%.4f,%.4f,%d,%.4f,%.4f\n', T(i).file, T(i).phase, T(i).n, ...
                T(i).fracWall, T(i).meanR, T(i).nRest, T(i).fracWallRest, T(i).meanRRest);
    end
    fclose(fid);
end


function q = prctile_(x, p)
    x = sort(x(:)); if isempty(x), q = NaN; return; end
    q = x(max(1, min(numel(x), round(p / 100 * numel(x)))));
end


function m = meanF(x)
    x = x(isfinite(x)); if isempty(x), m = NaN; else, m = mean(x); end
end


function s = shortName(f)
    [d, n] = fileparts(f); [~, d] = fileparts(d);
    s = fullfile(d, n);
end
