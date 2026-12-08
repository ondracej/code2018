function F = paperFigures(S, varargin)
%PAPERFIGURES  Figures 3-6 of the tadpole rest paper, made from the structs
%   that TadpoleSessionRun.m already produces. Nothing is recomputed from the
%   videos; every panel reads the tables and per-sample data in these structs.
%
%   S = struct('A1', A1, 'A2e', A2e, 'A2m', A2m, 'W1', W1, 'W2e', W2e, ...
%              'I61', I61, 'L61', L61, 'R52d', R52d, ...
%              'I52f', I52f, 'I61f', I61f, 'I104f', I104f);
%   paperFigures(S)                          % all figures
%   paperFigures(S, 'Figs', 6, 'OutDir', d)  % one figure, saved in folder d
%
%   Fields of S (missing fields skip the panels that need them):
%     A1, A2e, A2m   sleapIndividuals: 6-animal group, session 1; session 2
%                    evening + first hours of darkness; session 2 late night +
%                    morning (section 2b / 2d2)
%     W1, W2e        sleapWall for A1 and A2e (sections 2c / 2d2)
%     I61            sleapInteractions({A1, A2x})          (section 2g)
%     L61            sleapLeaders({A1, A2x})               (section 2g)
%     R52d           dlcGroupRest, 5-animal group 2        (section 9d)
%     I52f, I61f, I104f  groupInteractionsFree: 5-animal group 2, 6-animal
%                    group with labels ignored, 10-animal group 4
%
%   Options
%     'Figs'        which figures (default [3 4 5 6])
%     'OutDir'      folder for the figure files (default: none, not saved)
%     'LightsOff'   clock hour of lights-off (default 20 + 38/60)
%     'LightsOn'    clock hour of lights-on (default 8 + 31/60)
%     'PassHours'   tracked hours and animals for the pass rates of Fig. 6F,
%                   rows 5-animal group 2, 6-animal group, 10-animal group 4
%                   (default [17.6 5; 20.7 6; 7.3 10])
%     'FontSize'    (default 7, as printed at JEB column width)
%     'Formats'     files to write in OutDir: any of 'pdf' (vector), 'png' (300 dpi),
%                   'eps' (colour EPS, as print -depsc) (default all three)
%
%   Figures 1 and 2 of the draft (still fraction by hour; manual scoring of the
%   3-animal group) come from the automatic analysis and are not made here.
%   Fig. S1 (rest places and light) is the figure that sleapWall draws itself.

    p = inputParser;
    p.addParameter('Figs', [3 4 5 6]);
    p.addParameter('OutDir', '');
    p.addParameter('LightsOff', 20 + 38 / 60);
    p.addParameter('LightsOn', 8 + 31 / 60);
    p.addParameter('PassHours', [17.6 5; 20.7 6; 7.3 10]);
    p.addParameter('FontSize', 7);
    p.addParameter('Formats', {'pdf', 'png', 'eps'});
    p.parse(varargin{:});
    opt = p.Results;
    if ~isempty(opt.OutDir) && ~exist(opt.OutDir, 'dir'), mkdir(opt.OutDir); end

    C.dark = [0.20 0.25 0.55];  C.light = [0.93 0.60 0.10];
    C.grey = [0.6 0.6 0.6];     C.shade = [0.88 0.88 0.92];
    C.null = [0.75 0.75 0.75];
    C.animals = lines(6);
    F = struct();

    for k = opt.Figs(:)'
        switch k
            case 3, F.fig3 = fig3(S, opt, C);
            case 4, F.fig4 = fig4(S, opt, C);
            case 5, F.fig5 = fig5(S, opt, C);
            case 6, F.fig6 = fig6(S, opt, C);
            otherwise, warning('paperFigures:fig', 'No figure %d here.', k); continue
        end
        f = F.(sprintf('fig%d', k));
        if ~isempty(opt.OutDir) && isgraphics(f)
            base = fullfile(opt.OutDir, sprintf('Fig%d', k));
            for fmt = opt.Formats(:)'
                switch lower(fmt{1})
                    case 'pdf', exportgraphics(f, [base '.pdf'], 'ContentType', 'vector');
                    case 'png', exportgraphics(f, [base '.png'], 'Resolution', 300);
                    case {'eps', 'epsc'}                             % colour EPS (same as print -depsc), fonts kept as text
                        set(f, 'Renderer', 'painters');
                        print(f, [base '.eps'], '-depsc', '-painters');
                    otherwise, warning('paperFigures:fmt', 'Unknown format %s.', fmt{1});
                end
            end
            fprintf('Saved %s (%s)\n', base, strjoin(opt.Formats, ', '));
        end
    end
end


%% ===== Figure 3: individual movement in light and dark (6-animal group) =====
function f = fig3(S, opt, C)
    f = newFig(18, 12, opt);
    T = tiledlayout(f, 2, 4, 'TileSpacing', 'compact', 'Padding', 'compact');
    A = S.A1; b = A.blocks(1); pxmm = A.pxPerMm; lab = b.labels; nA = numel(lab);

    % (A) paths over 2 min, light and dark, on the jar outline
    if isfield(S, 'W1'), cen = S.W1.arena(1:2); R = S.W1.arena(3); else, cen = [nanmed(b.X(:)) nanmed(b.Y(:))]; R = NaN; end
    tOff = firstSwitch(A, 0);
    win = {tOff - 3600, 'light, 1 h before lights-off'; tOff + 5400, 'dark, 1.5 h after lights-off'};
    for w = 1:2
        ax = nexttile(T, w); hold(ax, 'on'); axis(ax, 'equal', 'off');
        m = b.t >= win{w, 1} & b.t < win{w, 1} + 120;
        if isfinite(R), circ(ax, 0, 0, R / pxmm, C.grey); end
        for a = 1:nA
            plot(ax, (b.X(m, a) - cen(1)) / pxmm, (b.Y(m, a) - cen(2)) / pxmm, '-', 'Color', C.animals(a, :), 'LineWidth', 0.6);
        end
        set(ax, 'YDir', 'reverse');
        title(ax, win{w, 2}, 'FontWeight', 'normal');
        if w == 1, panel(ax, 'A'); plot(ax, [-35 -25], [44 44], 'k-', 'LineWidth', 1); text(ax, -30, 48, '10 mm', 'HorizontalAlignment', 'center'); end
    end

    % (B) speed distribution in light and dark, with the rest threshold
    ax = nexttile(T, 3); hold(ax, 'on');
    spd = b.spd / pxmm; ed = logspace(-1.3, 1.6, 45); ctr = sqrt(ed(1:end - 1) .* ed(2:end));
    for ph = [1 0]
        v = spd(repmat(b.ph(:) == ph, 1, nA) & isfinite(spd));
        n = histcounts(v, ed, 'Normalization', 'probability');
        plot(ax, ctr, n, '-', 'Color', phCol(ph, C), 'LineWidth', 1);
    end
    xline(ax, A.restSpeedPx / pxmm, '--', 'Color', C.grey);
    set(ax, 'XScale', 'log'); xlabel(ax, 'Speed (mm s^{-1})'); ylabel(ax, 'Proportion of samples');
    legend(ax, {'Light', 'Dark', 'Rest threshold'}, 'Box', 'off', 'Location', 'northwest');
    panel(ax, 'B');

    % (C) rest per animal, dark vs light, both sessions
    ax = nexttile(T, 4); hold(ax, 'on');
    sets = {S.A1, '23 Jul', 'o'};
    if isfield(S, 'A2e'), sets(end + 1, :) = {S.A2e, '24 Jul', 's'}; end
    for s = 1:size(sets, 1)
        D = [paVal(sets{s, 1}, 'restPercent', 'light', lab), paVal(sets{s, 1}, 'restPercent', 'dark', lab)];
        pairLines(ax, D, C, sets{s, 3});
    end
    set(ax, 'XTick', [1 2], 'XTickLabel', {'Light', 'Dark'}, 'XLim', [0.6 2.4]);
    ylabel(ax, 'Rest (% of time)'); title(ax, 'Circles 23 Jul, squares 24 Jul', 'FontWeight', 'normal');
    panel(ax, 'C');

    % (D) mean speed of the group in 5-min bins over session 1
    ax = nexttile(T, 5, [1 2]); hold(ax, 'on');
    t0 = startHour(A); bin = floor(b.t(:) / 300); ub = unique(bin(isfinite(bin)));
    ms = nan(numel(ub), 1); dk = false(numel(ub), 1);
    for i = 1:numel(ub)
        w = bin == ub(i); ms(i) = mean(spd(w, :), 'all', 'omitnan'); dk(i) = mean(b.ph(w)) < 0.5;
    end
    hb = t0 + (ub + 0.5) * 300 / 3600;
    gap = [false; diff(ub) > 1]; ms(gap) = NaN;                     % no lines across tracking gaps
    plot(ax, hb, ms, 'k-', 'LineWidth', 0.8);
    yl = [0 max(ms) * 1.1]; ylim(ax, yl);
    shadeRuns(ax, hb, dk, 300 / 3600, C.shade, yl);
    xlabel(ax, 'Clock time (h; 24 = midnight)'); ylabel(ax, 'Mean speed (mm s^{-1})');
    xlim(ax, [floor(min(hb)) ceil(max(hb))]); panel(ax, 'D');

    % (E, F) session 2 by time of night: rest and median bout per animal
    if all(isfield(S, {'A2e', 'A2m'}))
        per = {S.A2e, 'light'; S.A2e, 'dark'; S.A2m, 'dark'; S.A2m, 'light'};
        names = {'Evening', 'Early dark', 'Late dark', 'Morning'};
        meas = {'restPercent', 'Rest (% of time)', 'E'; 'medianBoutS', 'Median rest bout (s)', 'F'};
        for q = 1:2
            ax = nexttile(T, 6 + q, [1 1]); hold(ax, 'on');
            V = nan(nA, 4);
            for j = 1:4, V(:, j) = paVal(per{j, 1}, meas{q, 1}, per{j, 2}, lab); end
            patch(ax, [1.5 3.5 3.5 1.5], [0 0 1 1] * 1e3, C.shade, 'EdgeColor', 'none');
            for a = 1:nA, plot(ax, 1:4, V(a, :), '-', 'Color', [C.grey 0.6], 'LineWidth', 0.6); end
            plot(ax, 1:4, mean(V, 1, 'omitnan'), 'k-o', 'LineWidth', 1.2, 'MarkerFaceColor', 'k', 'MarkerSize', 3);
            ylim(ax, [0 max(V(:)) * 1.1]);
            set(ax, 'XTick', 1:4, 'XTickLabel', names, 'XLim', [0.6 4.4]); xtickangle(ax, 30);
            ylabel(ax, meas{q, 2}); panel(ax, meas{q, 3});
            if q == 1, title(ax, 'Second session, by time of night', 'FontWeight', 'normal'); end
        end
    end
end


%% ===== Figure 4: wall following (6-animal group) =====
function f = fig4(S, opt, C)
    f = newFig(18, 10, opt);
    T = tiledlayout(f, 2, 4, 'TileSpacing', 'compact', 'Padding', 'compact');
    Ws = {}; if isfield(S, 'W1'), Ws{end + 1} = S.W1; end; if isfield(S, 'W2e'), Ws{end + 1} = S.W2e; end

    % (A, B) where the animals were, light and dark (log density, jar radii)
    ed = linspace(-1.1, 1.1, 89); ctr = (ed(1:end - 1) + ed(2:end)) / 2;
    [cx, cy] = meshgrid(ctr, ctr); outside = hypot(cx, cy) > 1.05;
    tl = {1, 'Light', 'A'; 0, 'Dark', 'B'};
    for q = 1:2
        H = zeros(numel(ctr));
        for k = 1:numel(Ws)
            s = Ws{k}.sample; m = repmat(s.ph(:) == tl{q, 1}, 1, size(s.xn, 2)) & isfinite(s.xn);
            h = histcounts2(double(s.yn(m)), double(s.xn(m)), ed, ed);
            H = H + h / max(1, sum(h(:))) / numel(Ws);
        end
        L = log10(H + 1e-6); L(outside) = NaN;
        ax = nexttile(T, q); imagesc(ax, ctr, ctr, L, 'AlphaData', ~isnan(L)); axis(ax, 'image', 'off'); hold(ax, 'on');
        circ(ax, 0, 0, 1, 'k'); colormap(ax, flipud(gray)); clim(ax, [-5 -1.5]);
        title(ax, tl{q, 2}, 'FontWeight', 'normal'); panel(ax, tl{q, 3});
        if q == 2, cb = colorbar(ax); cb.Label.String = 'log_{10} share of time'; end
    end

    % (C) distance from the wall, resting and moving, light and dark
    ax = nexttile(T, 3, [1 2]); hold(ax, 'on');
    ed = 0:1:40; ctr = ed(1:end - 1) + 0.5; sty = {'-', ':'};
    for ph = [1 0]
        for st = 1:2
            v = [];
            for k = 1:numel(Ws)
                s = Ws{k}.sample; sel = ternary(st == 1, s.resting, s.moving);
                m = repmat(s.ph(:) == ph, 1, size(s.dWall, 2)) & sel & isfinite(s.dWall);
                v = [v; s.dWall(m)]; %#ok<AGROW>
            end
            plot(ax, ctr, histcounts(v, ed, 'Normalization', 'probability'), sty{st}, 'Color', phCol(ph, C), 'LineWidth', 1);
        end
    end
    set(ax, 'YScale', 'log'); xlabel(ax, 'Distance from the wall (mm)'); ylabel(ax, 'Proportion of samples');
    legend(ax, {'Light, resting', 'Light, moving', 'Dark, resting', 'Dark, moving'}, 'Box', 'off');
    panel(ax, 'C');

    % (D, E) centre crossings and direction reversals per animal and session
    meas = {'centreCrossingsPerHour', 'Centre crossings (h^{-1})', 'D'; 'reversalsPerHour', 'Direction reversals (h^{-1})', 'E'};
    for q = 1:2
        ax = nexttile(T, 4 + q); hold(ax, 'on');
        mk = 'os';
        for k = 1:numel(Ws)
            lab = Ws{k}.labels;
            D = [waVal(Ws{k}, meas{q, 1}, 'light', lab), waVal(Ws{k}, meas{q, 1}, 'dark', lab)];
            pairLines(ax, D, C, mk(k));
        end
        set(ax, 'XTick', [1 2], 'XTickLabel', {'Light', 'Dark'}, 'XLim', [0.6 2.4]);
        ylabel(ax, meas{q, 2}); panel(ax, meas{q, 3});
    end
    ax = nexttile(T, 7, [1 2]); axis(ax, 'off');
    text(ax, 0, 0.5, {'Circles: 23 July; squares: 24 July (evening and first hours of darkness).', ...
                      'Near wall = body centre within 5 mm of the wall.'}, 'FontSize', opt.FontSize);
end


%% ===== Figure 5: hourly identity-free rest, 5-animal group 2 vs 6-animal group =====
function f = fig5(S, opt, C)
    f = newFig(12, 7, opt);
    ax = axes(f); hold(ax, 'on');
    dur = mod(opt.LightsOn - opt.LightsOff, 24);
    patch(ax, [0 dur dur 0], [0 0 100 100], C.shade, 'EdgeColor', 'none');
    leg = {}; h = [];
    if isfield(S, 'R52d')
        B = S.R52d.bins; tn = datenum(B.start, 'dd-mmm HH:MM');
        hod = mod(tn, 1) * 24 + 0.5;                                % bin centre, clock hours
        x = sinceLightsOff(hod, opt);
        [x, o] = sort(x); y = B.restPct(o);
        h(end + 1) = plot(ax, x, y, '-o', 'Color', [0.1 0.5 0.3], 'MarkerFaceColor', [0.1 0.5 0.3], 'MarkerSize', 3, 'LineWidth', 1);
        leg{end + 1} = '5-animal group 2 (19-20 Jul)';
    end
    sets = {'A1', '6-animal group, 23-24 Jul', 'o'; 'A2e', '6-animal group, 24-25 Jul', 's'; 'A2m', '', 's'};
    for s = 1:size(sets, 1)
        if ~isfield(S, sets{s, 1}), continue; end
        [x, y] = hourlyFreeRest(S.(sets{s, 1}), opt);
        hh = plot(ax, x, y, ['-' sets{s, 3}], 'Color', [0.55 0.1 0.1], 'MarkerFaceColor', 'w', 'MarkerSize', 3, 'LineWidth', 1);
        if ~isempty(sets{s, 2}), h(end + 1) = hh; leg{end + 1} = sets{s, 2}; end %#ok<AGROW>
    end
    xlim(ax, [-9 16]); ylim(ax, [0 100]);
    xlabel(ax, 'Hours since lights-off'); ylabel(ax, 'Rest, identity-free (% of animals)');
    legend(ax, h, leg, 'Box', 'off', 'Location', 'southwest');
    text(ax, dur / 2, 97, 'Dark', 'HorizontalAlignment', 'center', 'VerticalAlignment', 'top');
end


%% ===== Figure 6: neighbours interrupt rest =====
function f = fig6(S, opt, C)
    f = newFig(18, 11, opt);
    T = tiledlayout(f, 2, 4, 'TileSpacing', 'compact', 'Padding', 'compact');
    I = S.I61; Ts = I.summary;

    % (A) woken beyond baseline by prior rest duration
    ax = nexttile(T, 1); hold(ax, 'on');
    bins = {'3-10', '10-30', '30-120'};
    V = nan(3, 2);
    for j = 1:3
        V(j, 1) = sumVal(Ts, sprintf('dark, rested %s s', bins{j}), 'pAttributable');
        V(j, 2) = sumVal(Ts, sprintf('light, rested %s s', bins{j}), 'pAttributable');
    end
    phBars(ax, V, C); set(ax, 'XTick', 1:3, 'XTickLabel', strcat(bins, ' s'));
    xlabel(ax, 'Rested before the pass'); ylabel(ax, 'Woken beyond baseline'); ylim(ax, [0 1]);
    legend(ax, {'Dark', 'Light'}, 'Box', 'off'); panel(ax, 'A');

    % (B) by closest distance of the pass
    ax = nexttile(T, 2); hold(ax, 'on');
    rd = Ts.subset(startsWith(Ts.subset, 'dark, closest'));
    V = nan(numel(rd), 2); xl = cell(1, numel(rd));
    for j = 1:numel(rd)
        V(j, 1) = sumVal(Ts, rd{j}, 'pAttributable');
        V(j, 2) = sumVal(Ts, strrep(rd{j}, 'dark', 'light'), 'pAttributable');
        xl{j} = strtrim(strrep(rd{j}, 'dark, closest', ''));
    end
    phBars(ax, V, C); set(ax, 'XTick', 1:numel(rd), 'XTickLabel', xl);
    xlabel(ax, 'Closest distance of the pass'); ylim(ax, [0 1]); panel(ax, 'B');

    % (C) dark vs light per animal
    ax = nexttile(T, 3); hold(ax, 'on');
    P = I.perFocal; labs = unique(P.focal, 'stable'); D = nan(numel(labs), 2);
    for a = 1:numel(labs)
        D(a, 1) = valOf(P, strcmp(P.focal, labs{a}) & strcmp(P.phase, 'light'), 'pAttributable');
        D(a, 2) = valOf(P, strcmp(P.focal, labs{a}) & strcmp(P.phase, 'dark'), 'pAttributable');
    end
    pairLines(ax, D, C, 'o');
    set(ax, 'XTick', [1 2], 'XTickLabel', {'Light', 'Dark'}, 'XLim', [0.6 2.4]); ylim(ax, [0 1]);
    ylabel(ax, 'Woken beyond baseline'); panel(ax, 'C');

    % (D) starts of swimming followed by a resting neighbour within 3 s
    ax = nexttile(T, 4); hold(ax, 'on');
    Fo = I.follow; w = Fo.leaderStarts; wn = Fo.startsNear;
    obs = [sum(Fo.follows) / sum(w), sum(Fo.followsNear) / sum(wn)];
    nul = [sum(Fo.pFollowNull .* w, 'omitnan') / sum(w), sum(Fo.pFollowNearNull .* wn, 'omitnan') / sum(wn)];
    b = bar(ax, 1:2, [obs; nul]', 0.8, 'EdgeColor', 'none');
    b(1).FaceColor = [0.2 0.2 0.2]; b(2).FaceColor = C.null;
    set(ax, 'XTick', 1:2, 'XTickLabel', {'All pairs', 'Within 10 mm'});
    ylabel(ax, 'P(neighbour starts within 3 s)'); legend(ax, {'Observed', 'Shifted timelines'}, 'Box', 'off');
    panel(ax, 'D');

    % (E) coupling of activity, near and far
    if isfield(S, 'L61')
        ax = nexttile(T, 5); hold(ax, 'on');
        Cp = S.L61.coupling; ph = {'dark', 'light'}; V = nan(4, 2); xl = {};
        for q = 1:2
            r = strcmp(Cp.phase, ph{q});
            V(2 * q - 1, :) = [valOf(Cp, r, 'pOtherMoving_focalMoving_near'), valOf(Cp, r, 'null_near')];
            V(2 * q, :) = [valOf(Cp, r, 'pOtherMoving_focalMoving_far'), valOf(Cp, r, 'null_far')];
            xl = [xl, {sprintf('%s <10 mm', ph{q}), sprintf('%s >30 mm', ph{q})}]; %#ok<AGROW>
        end
        b = bar(ax, V, 0.8, 'EdgeColor', 'none'); b(1).FaceColor = [0.2 0.2 0.2]; b(2).FaceColor = C.null;
        set(ax, 'XTick', 1:4, 'XTickLabel', xl); xtickangle(ax, 30); ylim(ax, [0 1]);
        ylabel(ax, 'P(other moving | focal moving)'); panel(ax, 'E');
    end

    % (F, G) across groups: passes per animal and hour; woken beyond baseline
    G = {'I52f', '5-animal 2'; 'I61f', '6-animal'; 'I104f', '10-animal 4'};
    have = isfield(S, G(:, 1)');
    if any(have)
        rate = nan(3, 1); pa = nan(3, 2);
        for g = find(have)
            Tg = S.(G{g, 1}).summary;
            rate(g) = sumVal(Tg, 'all', 'approaches') / prod(opt.PassHours(g, :));
            pa(g, :) = [sumVal(Tg, 'dark', 'pAttributable'), sumVal(Tg, 'light', 'pAttributable')];
        end
        ax = nexttile(T, 6); bar(ax, rate, 0.6, 'FaceColor', [0.3 0.3 0.3], 'EdgeColor', 'none');
        set(ax, 'XTick', 1:3, 'XTickLabel', G(:, 2), 'YScale', 'log'); xtickangle(ax, 30);
        ylabel(ax, 'Close passes per animal and hour'); panel(ax, 'F');
        ax = nexttile(T, 7); hold(ax, 'on'); phBars(ax, pa, C);
        set(ax, 'XTick', 1:3, 'XTickLabel', G(:, 2)); xtickangle(ax, 30); ylim(ax, [0 0.6]);
        ylabel(ax, 'Woken beyond baseline (identity-free)'); panel(ax, 'G');
    end
    ax = nexttile(T, 8); axis(ax, 'off');
    text(ax, 0, 0.5, {'A-E: 6-animal group, proofread identities, both sessions.', ...
                      'F, G: identity-free test; 10-animal group 4: light only.'}, 'FontSize', opt.FontSize);
end


%% ===== helpers =====
function f = newFig(wCm, hCm, opt)
    f = figure('Color', 'w', 'Units', 'centimeters', 'Position', [2 2 wCm hCm]);
    set(f, 'DefaultAxesFontSize', opt.FontSize, 'DefaultTextFontSize', opt.FontSize, ...
        'DefaultAxesFontName', 'Arial', 'DefaultTextFontName', 'Arial', 'DefaultAxesTickDir', 'out', ...
        'DefaultAxesBox', 'off', 'DefaultAxesLineWidth', 0.5, 'DefaultLegendFontSize', opt.FontSize - 1);
end

function panel(ax, s)
    text(ax, -0.18, 1.08, s, 'Units', 'normalized', 'FontWeight', 'bold', 'FontSize', 9);
end

function c = phCol(ph, C)
    if ph == 0, c = C.dark; else, c = C.light; end
end

function circ(ax, x0, y0, r, col)
    a = linspace(0, 2 * pi, 200); plot(ax, x0 + r * cos(a), y0 + r * sin(a), '-', 'Color', col, 'LineWidth', 0.5);
end

function pairLines(ax, D, C, mk)
% one grey line per animal from column 1 (light) to column 2 (dark), mean in black
    for a = 1:size(D, 1)
        plot(ax, [1 2], D(a, :), ['-' mk], 'Color', C.grey, 'MarkerSize', 3, 'MarkerFaceColor', 'w', 'LineWidth', 0.6);
    end
    plot(ax, [1 2], mean(D, 1, 'omitnan'), ['-' mk], 'Color', 'k', 'MarkerFaceColor', 'k', 'MarkerSize', 4, 'LineWidth', 1.2);
end

function phBars(ax, V, C)
% V: rows = categories, columns = dark, light
    b = bar(ax, V, 0.8, 'EdgeColor', 'none');
    b(1).FaceColor = C.dark; if numel(b) > 1, b(2).FaceColor = C.light; end
end

function v = paVal(A, field, ph, labs)
% per-animal value from sleapIndividuals' perAnimal table, in the order of labs
    T = A.perAnimal; v = nan(numel(labs), 1);
    if strcmp(field, 'meanSpeed')
        if any(strcmp(T.Properties.VariableNames, 'meanSpeedMmS')), field = 'meanSpeedMmS'; else, field = 'meanSpeedPxS'; end
    end
    for i = 1:numel(labs)
        r = find(strcmp(T.animal, labs{i}) & strcmp(T.phase, ph), 1);
        if ~isempty(r), v(i) = T.(field)(r); end
    end
end

function v = waVal(W, field, ph, labs)
    T = W.perAnimal; v = nan(numel(labs), 1);
    for i = 1:numel(labs)
        r = find(strcmp(T.animal, labs{i}) & strcmp(T.phase, ph), 1);
        if ~isempty(r), v(i) = T.(field)(r); end
    end
end

function v = sumVal(T, subset, field)
    r = find(strcmp(T.subset, subset), 1);
    if isempty(r), v = NaN; else, v = T.(field)(r); end
end

function v = valOf(T, r, field)
    r = find(r, 1);
    if isempty(r), v = NaN; else, v = T.(field)(r); end
end

function t = firstSwitch(A, newPhase)
% time (s from the session start) of the first switch into newPhase (0 = lights-off)
    sw = A.switchTimes; r = find(sw(:, 2) == newPhase, 1);
    if isempty(r), t = A.blocks(1).t(1) + 3600; else, t = sw(r, 1); end
end

function h = startHour(A)
% clock hour of the session start
    t0 = datenum(A.options.StartTime, 'yyyy-mm-dd HH:MM:SS');
    h = mod(t0, 1) * 24;
end

function x = sinceLightsOff(hod, opt)
% clock hours -> hours since lights-off; afternoon and evening before lights-off negative
    x = mod(hod - opt.LightsOff, 24);
    x(x > 15.5) = x(x > 15.5) - 24;
end

function shadeRuns(ax, x, on, w, col, yl)
% shade contiguous runs of bins (centres x, width w) where on is true, behind the data
    on = on(:)'; x = x(:)';
    d = diff([0 on 0]); s = find(d == 1); e = find(d == -1) - 1;
    for k = 1:numel(s)
        h = patch(ax, [x(s(k)) - w / 2, x(e(k)) + w / 2, x(e(k)) + w / 2, x(s(k)) - w / 2], yl([1 1 2 2]), col, ...
                  'EdgeColor', 'none', 'HandleVisibility', 'off');
        uistack(h, 'bottom');
    end
end

function m = nanmed(v)
    m = median(v(isfinite(v)));
end

function out = ternary(c, a, b)
    if c, out = a; else, out = b; end
end

function [x, y] = hourlyFreeRest(A, opt)
% identity-free rest per clock hour (same test as dlcGroupRest and the
% 'Identity-free group rest' line of sleapIndividuals), x = hours since lights-off
    b = A.blocks(1);
    [nd, nr, tt] = freeRestCount(b.t, b.X, b.Y, 1, A.restSpeedPx);
    habs = startHour(A) + tt / 3600;                               % hours from the start day's midnight
    hb = floor(habs); ub = unique(hb);
    y = nan(numel(ub), 1);
    for i = 1:numel(ub)
        w = hb == ub(i);
        if sum(nd(w)) > 600, y(i) = 100 * sum(nr(w)) / sum(nd(w)); end   % at least ~1 animal-min of samples
    end
    x = sinceLightsOff(mod(ub + 0.5, 24), opt);
    [x, o] = sort(x); y = y(o);
end

function [nd, nr, tt] = freeRestCount(t, X, Y, lag, speed)
% copy of sleapIndividuals' groupRestCount: an animal rests at t if some
% detection lies within speed*lag of it at t-lag and at t+lag; labels unused
    maxD = speed * lag; nF = numel(t);
    nd = zeros(nF, 1); nr = zeros(nF, 1); okF = false(nF, 1);
    tol = 0.3 * lag; t = t(:);
    I1 = interp1(t, (1:nF)', t - lag, 'nearest'); I2 = interp1(t, (1:nF)', t + lag, 'nearest');
    for f = 1:nF
        i1 = I1(f); i2 = I2(f);
        if isnan(i1) || isnan(i2) || abs(t(i1) - (t(f) - lag)) > tol || abs(t(i2) - (t(f) + lag)) > tol, continue; end
        a = isfinite(X(f, :)); b = isfinite(X(i1, :)); c = isfinite(X(i2, :));
        if ~any(a) || sum(b) < sum(a) || sum(c) < sum(a), continue; end
        x = X(f, a)'; y = Y(f, a)';
        db = min(hypot(x - X(i1, b), y - Y(i1, b)), [], 2);
        dc = min(hypot(x - X(i2, c), y - Y(i2, c)), [], 2);
        nd(f) = numel(x); nr(f) = sum(db <= maxD & dc <= maxD); okF(f) = true;
    end
    nd = nd(okF); nr = nr(okF); tt = t(okF);
end
