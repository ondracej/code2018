function R = groupActivity(videos, varargin)
%GROUPACTIVITY  Group activity, number of animals moving, and clustering
%from overhead videos of many tadpoles, without identity tracking.
%
%   R = groupActivity(videoFolder)              % all .avi in the folder
%   R = groupActivity({'v001.avi', 'v002.avi'})  % consecutive videos, in order
%   R = groupActivity(..., 'Preview', 4)        % only show detections on
%                                               % 4 light + 4 dark frames
%   groupActivity(videoFolder, 'Seed', 5)       % click animals in 5 light +
%                                               % 5 dark frames (calibration)
%
%   Per real (non-duplicate) frame:
%     MOTION  The frame is compared with the previous real frame (0.5 s
%             earlier at 2 fps). Pixels that changed by more than K x the
%             frame's own noise level count as moving. Tadpoles are darker
%             than the background, so a spot that became DARKER is where a
%             moving animal now is; such spots (merged within a few pixels)
%             are counted as moving animals.
%             The noise level is measured in every frame difference, so the
%             same settings work in the bright light phase and in the dark,
%             noisier, less sharp IR phase. Brightness is normalised per
%             frame; differences across a light/dark switch are skipped.
%   BODIES  Every 'BodyEvery' seconds, all animals (also resting ones) are
%             detected as dark spots against the local background, after
%             removing fixed structures (dish rim, scratches, labels): these
%             are taken from the median of 120 frames spread over the whole
%             recording, separately for light and dark. Their
%             positions give nearest-neighbour distances (clustering) and
%             distance from the dish centre.
%
%   Animals that overlap merge into one spot, so counts are lower bounds
%   when animals are clumped.
%
%   Options
%     'ROI'          [cx cy r] circle (pixels) of the area to analyse.
%                    Default []: draw a circle centred on the dish on the
%                    first frame (saved as roi.mat in OutFolder). If clicks
%                    exist (see 'Seed'), the radius is then set to the
%                    farthest clicked animal + 'ROIMargin', so animals on
%                    the sloped wall are included and reflections beyond
%                    the water edge are not. Passing 'ROI' fixes the circle.
%     'ROIFromClicks'  default true
%     'ROIMargin'    px added to the farthest click (default 10)
%     'OutFolder'    results folder (default 'groupActivity_results')
%     'StartTime'    clock time of the first frame, e.g.
%                    datenum(2019,7,5,12,22,23) -> clock time in outputs
%     'LocalContrast'  measure darkness relative to the LOCAL brightness
%                    around each spot instead of the whole dish (default
%                    true). An animal in a shadowy part of the dark IR image
%                    then counts as much as one in a bright part - like
%                    turning the brightness up where the image is dark.
%     'MoveLag'      'moving' = the body moved within the last MoveLag
%                    seconds: each real frame is compared with the real frame
%                    MoveLag s earlier (default 1)
%     'CalibrateMotion'  with a movement check (see 'CheckMotion'), set the
%                    movement threshold per phase from your corrections
%                    (default true)
%     'K'            motion threshold, x frame noise (default 5)
%     'MinContrast'  ... and at least this darkening, as a fraction of the
%                    frame brightness (default 0.2). Separates a body that
%                    moved from tail beating in place and wall reflections.
%     'MinArea'      min. size of a moving spot, px (default 15)
%     'MoveNeedsBody'  count a moving spot only if it is a dark object in
%                    the current frame, at least 'MoveDarkFrac' (default
%                    0.5) x the body contrast darker than its surroundings
%                    (default true). Removes flicker of reflections and IR
%                    noise. At most NAnimals count as moving.
%     'Merge'        merge moving pixels closer than this, px (default 10)
%     'Sigma'        smoothing before differencing, px (default 1.5)
%     'BodyEvery'    seconds between body detections (default 10)
%     'BodyK'        body threshold, x local noise (default 4)
%     'BodyMinContrast'  ... and at least this darkness vs. surroundings, as a
%                    fraction of brightness (default 0.2). Normally calibrated
%                    from your clicks ([dark light]); if YOU set it, your value
%                    is used and the calibration only reports how well it does.
%     'BodyMerge'    merge body pieces closer than this, px (default 6)
%     'BodyMinArea'  min. body size, px (default 15)
%     'BodyBg'       scale of the local background, px (default 12)
%     'DupTol'       max. pixel difference for a duplicate frame (default 0)
%     'BinSec'       bin size of the summary time series, s (default 60)
%     'PhaseThreshold'  ROI brightness separating light/dark (default: auto)
%     'MaxFrames'    stop each video after this many frames (for tests)
%     'ExcludeDark'  large fixed objects darker than this fraction of the
%                    median brightness (e.g. speaker, cable) are masked out
%                    (default 0.45; set 0 to switch off)
%     'ExcludeMinArea'  min. size of such objects, px (default 800)
%     'ExcludeGrow'  the masked object is grown by this many px (default 12);
%                    increase if detections line up along its edge
%     'DrawExclude'  true: draw extra areas to leave out (polygons) on the
%                    dark-phase average image, e.g. where false detections
%                    line up along the speaker edge. Detections from frames
%                    across the whole recording are shown as dots to guide
%                    you. Click corners, Enter closes an area, Enter with
%                    no clicks finishes. Saved as
%                    exclude_extra.mat in OutFolder and used in all later
%                    runs (delete the file to remove them).
%     'NAnimals'     animals per dish (default 10). If more bodies are
%                    found, only the NAnimals darkest are kept; if fewer,
%                    the shortfall is recorded (overlapping/hidden animals).
%                    [] = no cap.
%     'Seed'         n > 0: CLICK MODE. Shows n light and n dark frames
%                    spread over the recording (full frame); click the gut
%                    of every tadpole you can see. Controls: Up/Down
%                    brightness, C contrast, scroll zoom, Left/Right step
%                    through -3...+3 s, P plays that as a loop, M marks
%                    moving animals red, right-click removes, Enter done,
%                    Esc skip frame, Q (or closing the window) stops the
%                    session. Saved to
%                    OutFolder/seeds.mat after each frame. Later runs use
%                    the clicks to set the analysis circle, the body
%                    contrast and the dark-phase motion threshold, and report
%                    the cross-validated detection accuracy.
%     'CheckMotion'  n > 0: CHECK MODE for movement detection. Shows n dark
%                    and n light frames with the spots counted as moving
%                    (red +). Rule: moving = the BODY moved between -MoveLag
%                    (key B) and 0 s. Click a + that did not move (grey x) and
%                    click bodies that moved but have no + (green o); P /
%                    arrows / M as in click mode. Saved to motion_check.mat;
%                    every later run sets the movement threshold per phase
%                    from it and prints the cross-validated precision
%                    (crosses that are moving animals) and recall (moving
%                    animals found).
%     'Drift'        s > 0: DRIFT MODE. Every s seconds over the whole
%                    recording, each detected animal is followed for 1 s and
%                    3 s (image-patch matching in 0.5-s steps, no
%                    identities) and classed as still / in place (back and
%                    forth) / drifting / swimming. Also: whether the jar or
%                    camera moved (shift of the dish rim), how parallel the
%                    drift directions of the animals are (vs. chance), and
%                    whether they circle around the jar together (convection).
%                    Saved as drift.mat / drift_samples.csv; figure.
%     'Events'       true: EVENT MODE. Around every sound in 'PlaybackLog'
%                    (and 'NControls' control times per sound: same phase,
%                    >= 'MinDistanceMin' min from any sound) the drift
%                    sampling is done every 'EventStep' s (default 0.5 =
%                    every real frame) from -EventWin(1) to +EventWin(2) s
%                    (default [30 30]). Needs 'StartTime' = clock time
%                    (datenum) of the first frame of the first analysed
%                    video. Saved as events.mat; pool several recordings
%                    with playbackAnalysis.
%     'ClassExamples'  n > 0: EXAMPLES MODE. Picks random moments, follows
%                    every animal for 3 s as in drift mode and saves, per
%                    phase and class (still / in place / drifting /
%                    swimming), n examples as an image: one row per animal,
%                    7 crops 0.5 s apart, a red dot at its start position
%                    and green dots where it was followed to. Use it to see
%                    whether the classes match what you see, and to set
%                    StillPx / InPlacePx / SwimPx. Saved as
%                    examples_<phase>_<class>.png (+ a table in
%                    class_examples.csv).
%     'StillPx'      still: moved less than this in 3 s (default 4 px)
%     'SwimPx'       swimming: moved more than this in 1 s (default 8 px;
%                    or [dark light]) and at least half of it net in 3 s
%     'InPlacePx'    (or [dark light]) in place: not swimming, but the path over 3 s (six
%                    0.5-s steps) is longer than this (default 7 px) while
%                    the net displacement is less than half the path, i.e.
%                    back-and-forth / rocking without going anywhere.
%                    Otherwise: still (< StillPx net) or drifting.
%     'CalibrateSwim'  with a movement check (motion_check.mat), set SwimPx
%                    per phase from your judgement of which bodies moved
%                    within 1 s, and report cross-validated precision /
%                    recall of the swimming class (default true)
%     'DriftSearch'  search radius per 1-s step when following an animal
%                    (default 60 px; the 3-s displacement is three 1-s
%                    steps); animals not re-found are counted as 'lost'
%     'MatchRadius'  max. distance detection-click to count as found, px
%                    (default 15)
%     'ScaleMotion'  with clicks: scale the dark-phase motion threshold by
%                    how much less contrasted the animals are in the dark,
%                    so 'moving' is equally strict in light and dark
%                    (default true). MinContrast can also be given as
%                    [dark light] directly.
%     'BodyScale'    animal size relative to the 10-animal groups (default
%                    1). E.g. 2 for animals twice as long: all size settings
%                    that you do not set yourself are scaled with it
%                    (local background BodyBg, merging of eyes / gut / body
%                    into one animal BodyMerge and Merge, minimum spot sizes,
%                    match radius, smoothing, StillPx, SwimPx, DriftSearch,
%                    patch size for following, calibration grids). Use it
%                    when larger animals are split into several detections
%                    (e.g. the eyes found as separate animals).
%     'Preview'      n > 0: show detections on n light and n dark frames,
%                    then stop. Use this to check/tune K, MinArea, BodyK.
%
%   Output R (also saved to OutFolder/results.mat; per-bin table as CSV)
%     .frames   per real frame: t (s), phase (1 light, 0 dark), energy
%               (fraction of ROI pixels changed), nMoving, video, frame
%     .moving   per moving spot: t, x, y, area   (for heat maps)
%     .bodies   per body snapshot: t, phase, nBodies, meanNN, medianNN
%               (nearest-neighbour distance, px), meanRadial (0 = centre,
%               1 = ROI edge), positions {cell}
%     .bins     per BinSec: tStart, clock, phase, energy, nMoving (mean),
%               nMovingMax, fracAnyMoving, nBodies, meanNN, meanRadial,
%               fracComplete (snapshots with all NAnimals found),
%               meanNNcomplete (NN distance from complete snapshots only)
%     .calibration  per phase: chosen contrast, cross-validated hit rate,
%               false detections per frame, position error (if seeded)
%   Processed videos are cached in OutFolder, so an interrupted run
%   continues where it stopped (delete the cache files to recompute).

    p = inputParser;
    p.addParameter('ROI', []);
    p.addParameter('OutFolder', 'groupActivity_results');
    p.addParameter('StartTime', []);
    p.addParameter('K', 5);
    p.addParameter('MinArea', 15);
    p.addParameter('Merge', 10);
    p.addParameter('MinContrast', 0.2);
    p.addParameter('BodyMinContrast', 0.2);
    p.addParameter('BodyMerge', 6);
    p.addParameter('Sigma', 1.5);
    p.addParameter('BodyEvery', 10);
    p.addParameter('BodyK', 4);
    p.addParameter('BodyMinArea', 15);
    p.addParameter('BodyBg', 12);
    p.addParameter('DupTol', 0);
    p.addParameter('BinSec', 60);
    p.addParameter('PhaseThreshold', []);
    p.addParameter('MaxFrames', Inf);
    p.addParameter('Preview', 0);
    p.addParameter('ExcludeDark', 0.45);
    p.addParameter('NAnimals', 10);
    p.addParameter('Seed', 0);
    p.addParameter('MatchRadius', 15);
    p.addParameter('ScaleMotion', true);
    p.addParameter('ROIFromClicks', true);
    p.addParameter('MoveNeedsBody', true);
    p.addParameter('MoveDarkFrac', 0.5);
    p.addParameter('LocalContrast', true);
    p.addParameter('ROIMargin', 10);
    p.addParameter('ExcludeMinArea', 800);
    p.addParameter('ExcludeGrow', 12);
    p.addParameter('DrawExclude', false);
    p.addParameter('CheckMotion', 0);
    p.addParameter('MoveLag', 1);
    p.addParameter('Drift', 0);
    p.addParameter('StillPx', 4);
    p.addParameter('InPlacePx', 7);
    p.addParameter('ClassExamples', 0);
    p.addParameter('SwimPx', 8);
    p.addParameter('DriftSearch', 60);
    p.addParameter('CalibrateSwim', true);
    p.addParameter('Events', false);
    p.addParameter('PlaybackLog', '');
    p.addParameter('EventWin', [30 30]);
    p.addParameter('EventStep', 0.5);
    p.addParameter('NControls', 3);
    p.addParameter('MinDistanceMin', 10);
    p.addParameter('EventSeed', 1);
    p.addParameter('CalibrateMotion', true);
    p.addParameter('Plot', true);
    p.addParameter('BodyScale', 1);
    p.parse(varargin{:});
    opt = p.Results;
    opt = applyBodyScale(opt, p.UsingDefaults);
    opt.userContrast = ~any(strcmp(p.UsingDefaults, 'BodyMinContrast'));   % set by you: not overridden
    userROI = ~isempty(opt.ROI);

    vids = listVideos(videos);
    if ~exist(opt.OutFolder, 'dir'), mkdir(opt.OutFolder); end
    fprintf('%d video(s)\n', numel(vids));

    % ---- ROI ---------------------------------------------------------------
    first = toGray(readOne(vids{1}, 1));
    roiFile = fullfile(opt.OutFolder, 'roi.mat');
    if isempty(opt.ROI)
        if exist(roiFile, 'file')
            tmp = load(roiFile); opt.ROI = tmp.roi;
            fprintf('Using saved circle %s (centre x, y, radius)\n', mat2str(round(opt.ROI)));
        else
            opt.ROI = drawRoi(first);
            roi = opt.ROI; save(roiFile, 'roi');
        end
    end
    roughROI = opt.ROI;
    [H, Wd] = size(first);
    [xx, yy] = meshgrid(1:Wd, 1:H);
    rr = hypot(xx - opt.ROI(1), yy - opt.ROI(2)) / opt.ROI(3);
    mask = rr <= 1;

    % ---- video info, light/dark threshold ------------------------------------
    nF = zeros(numel(vids), 1); fps = nF;
    for k = 1:numel(vids)
        v = VideoReader(vids{k});
        nF(k) = numFrames(v); fps(k) = v.FrameRate;
    end
    tOff = [0; cumsum(nF(1:end - 1) ./ fps(1:end - 1))];
    % sample frames spread over the whole recording: light/dark threshold
    % and the static background (dish rim, scratches) of each phase
    nS = 120;
    cum = [0; cumsum(nF)];
    gIdx = unique(round(linspace(1, cum(end), nS)));
    samp = cell(numel(gIdx), 1); b = nan(1, numel(gIdx));
    for j = 1:numel(gIdx)
        k = find(cum < gIdx(j), 1, 'last');
        f = double(toGray(readOne(vids{k}, gIdx(j) - cum(k))));
        b(j) = median(f(mask));
        samp{j} = f;
    end
    if isempty(opt.PhaseThreshold)
        opt.PhaseThreshold = twoCluster(b);
        fprintf('Light/dark threshold (ROI median brightness): %.1f  (dark ~%.0f, light ~%.0f)\n', ...
                opt.PhaseThreshold, median(b(b < opt.PhaseThreshold)), ...
                median(b(b >= opt.PhaseThreshold)));
    end

    % ---- click mode / analysis circle from clicks ----------------------------
    seedFile = fullfile(opt.OutFolder, 'seeds.mat');
    if opt.Seed > 0
        seedFrames(vids, cum, gIdx, b, mask, opt, seedFile, nF, fps);
        R = [];
        return
    end
    if ~userROI && opt.ROIFromClicks && exist(seedFile, 'file')
        opt.ROI = roiFromClicks(seedFile, roughROI, opt.ROIMargin);
        rr = hypot(xx - opt.ROI(1), yy - opt.ROI(2)) / opt.ROI(3);
        mask = rr <= 1;
        for j = 1:numel(samp), b(j) = median(samp{j}(mask)); end
    end

    opt.static = cell(1, 2);                       % {dark, light}
    for ph = [0 1]
        sel = find((b >= opt.PhaseThreshold) == ph);
        if numel(sel) >= 8
            st = zeros([size(first), numel(sel)], 'single');
            for j = 1:numel(sel)
                g = samp{sel(j)} / max(b(sel(j)), 1);
                st(:, :, j) = single(localContrast(gauss(g, opt.Sigma), g, opt));
            end
            opt.static{ph + 1} = double(median(st, 3));
        else
            opt.static{ph + 1} = zeros(size(first));
        end
    end
    % exclude large fixed dark objects (speaker, cable): very dark in the
    % median image of either phase and larger than a tadpole
    excl = false(size(first));
    mdPh = {[], []};
    for ph = [0 1]
        sel = find((b >= opt.PhaseThreshold) == ph);
        if numel(sel) >= 8
            st = zeros([size(first), numel(sel)], 'single');
            for j = 1:numel(sel), st(:, :, j) = single(samp{sel(j)} / max(b(sel(j)), 1)); end
            md = double(median(st, 3));
            mdPh{ph + 1} = md;
            excl = excl | bwareaopen(md < opt.ExcludeDark & mask, opt.ExcludeMinArea);
        end
    end
    if any(excl(:))
        excl = imdilate(excl, strel('disk', opt.ExcludeGrow, 0));
        fprintf('Excluded large fixed dark object(s) (speaker/cable): %.1f%% of ROI\n', ...
                100 * sum(excl(:) & mask(:)) / sum(mask(:)));
        mask = mask & ~excl;
    end
    % extra areas drawn by the user (e.g. false detections along an edge)
    extra = false(size(first));
    extraFile = fullfile(opt.OutFolder, 'exclude_extra.mat');
    if opt.DrawExclude
        show = mdPh{1}; if isempty(show), show = mdPh{2}; end
        % where do detections pile up over the whole recording? (sampled
        % frames, both phases) -> shown on the drawing image
        hot = zeros(0, 3);
        for j = 1:numel(samp)
            ph = double(b(j) >= opt.PhaseThreshold);
            g = samp{j} / max(b(j), 1);
            [hp, sh] = bodyMap(gauss(g, opt.Sigma), g, mask, opt, ph);
            P = detectBodies(hp, sh, mask, phaseContrast(opt, ph), opt);
            hot = [hot; P, repmat(ph, size(P, 1), 1)]; %#ok<AGROW>
        end
        polys = drawExclusions(show, mask, opt.ROI, hot);
        save(extraFile, 'polys');
        fprintf('Saved %d extra excluded area(s) to %s\n', numel(polys), extraFile);
    end
    if exist(extraFile, 'file')
        tmp = load(extraFile);
        for q = 1:numel(tmp.polys)
            extra = extra | poly2mask(tmp.polys{q}(:, 1), tmp.polys{q}(:, 2), H, Wd);
        end
        if any(extra(:))
            fprintf('Extra excluded area(s) you drew: %.1f%% of ROI\n', ...
                    100 * sum(extra(:) & mask(:)) / sum(mask(:)));
            mask = mask & ~extra;
        end
    end
    opt.excluded = excl | extra;
    opt.extraSig = [sum(extra(:)), sum(find(extra))];
    clear samp st

    calib = [];
    if exist(seedFile, 'file')
        [opt, calib] = calibrateFromSeeds(seedFile, mask, opt);
    end

    checkFile = fullfile(opt.OutFolder, 'motion_check.mat');
    if opt.CheckMotion > 0
        checkMotion(vids, cum, gIdx, b, mask, opt, nF, fps, checkFile);
        R = [];
        return
    end
    motionCheck = [];
    if exist(checkFile, 'file')
        motionCheck = summariseMotionCheck(checkFile);
        if opt.CalibrateMotion
            [opt, mcal] = calibrateMotion(checkFile, mask, opt);
            motionCheck = struct('check', motionCheck, 'calibration', mcal);
        end
    end

    if opt.ClassExamples > 0
        R = classExamples(vids, nF, fps, mask, rr, opt);
        return
    end
    if opt.Drift > 0
        R = driftAnalysis(vids, nF, fps, mask, rr, opt);
        return
    end
    if opt.Events
        R = eventAnalysis(vids, nF, fps, mask, rr, opt);
        return
    end

    if opt.Preview > 0
        previewDetections(vids, nF, mask, rr, opt);
        R = [];
        return
    end

    % ---- process videos ------------------------------------------------------
    F = []; M = []; B = emptyBodies();
    for k = 1:numel(vids)
        [~, nm] = fileparts(vids{k});
        cache = fullfile(opt.OutFolder, ['cache_', nm, '.mat']);
        key = settingsKey(opt);
        c = [];
        if exist(cache, 'file')
            c = load(cache);
            if isfield(c, 'key') && isequal(c.key, key)
                fprintf('[%d/%d] %s: cached\n', k, numel(vids), nm);
            else
                fprintf('[%d/%d] %s: settings changed since cache, recomputing\n', k, numel(vids), nm);
                c = [];
            end
        end
        if isempty(c)
            c = processVideo(vids{k}, k, tOff(k), mask, rr, opt);
            c.key = key; c.tOff = tOff(k);
            save(cache, '-struct', 'c');
        end
        % the position of this video in the recording may have changed since
        % it was cached (videos added/removed): correct times and video no.
        if isfield(c, 'tOff'), dt0 = tOff(k) - c.tOff; else, dt0 = 0; end
        if ~isempty(c.F), c.F(:, 1) = c.F(:, 1) + dt0; c.F(:, 5) = k; end
        if ~isempty(c.M), c.M(:, 1) = c.M(:, 1) + dt0; end
        for q = 1:numel(c.B), c.B(q).t = c.B(q).t + dt0; end
        if ~isfield(c, 'tOff')
            fprintf(['   (cache from an older version: times assume the same video list as ', ...
                     'then; delete cache_*.mat if videos were added or removed)\n']);
        end
        F = [F; c.F]; M = [M; c.M]; B = [B, c.B]; %#ok<AGROW>
    end

    R.frames = array2struct(F, {'t', 'phase', 'energy', 'nMoving', 'video', 'frame'});
    R.moving = array2struct(M, {'t', 'x', 'y', 'area'});
    R.bodies = B;
    R.roi = opt.ROI;
    R.calibration = calib;
    R.motionCheck = motionCheck;
    R.options = opt;
    R.bins = makeBins(F, B, opt);
    save(fullfile(opt.OutFolder, 'results.mat'), 'R');
    writeBins(R.bins, fullfile(opt.OutFolder, 'activity_bins.csv'));
    fprintf('Saved %s\n', fullfile(opt.OutFolder, 'results.mat'));
    if opt.Plot, plotResults(R, opt); end
end


% =========================================================================
function c = processVideo(file, vidNo, tOff, mask, rr, opt)
    v = VideoReader(file);
    fps = v.FrameRate;
    [~, nm] = fileparts(file);
    F = zeros(0, 6); M = zeros(0, 4);
    B = emptyBodies();
    prevRaw = []; bufT = []; bufG = {}; bufP = [];
    i = 0; nNew = 0; nextBody = -Inf; t0 = tic;
    nTot = min(numFrames(v), opt.MaxFrames);
    while hasFrame(v) && i < opt.MaxFrames
        raw = readFrame(v); i = i + 1;
        if size(raw, 3) == 3, raw = raw(:, :, 1); end
        if ~isempty(prevRaw) && isDuplicate(raw, prevRaw, opt.DupTol)
            continue
        end
        prevRaw = raw; nNew = nNew + 1;
        t = tOff + (i - 1) / fps;
        g = double(raw);
        med = median(g(mask));
        phase = double(med >= opt.PhaseThreshold);
        g = g / max(med, 1);                       % brightness normalisation
        gs = gauss(g, opt.Sigma);
        energy = NaN; nMov = NaN;
        % comparison: the last real frame at least MoveLag s earlier, same
        % phase, no light switch in between
        jb = find(bufT <= t - opt.MoveLag + 0.05, 1, 'last');
        if ~isempty(jb) && (t - bufT(jb)) <= opt.MoveLag + 1 && all(bufP(jb:end) == phase)
            prevN = bufG{jb};
            if opt.MoveNeedsBody
                [hp, sh] = bodyMap(gs, g, mask, opt, phase);
                [energy, cents, areas] = motion(gs, prevN, mask, opt, phase, hp, sh);
            else
                [energy, cents, areas] = motion(gs, prevN, mask, opt, phase);
            end
            nMov = numel(areas);
            if nMov
                M = [M; repmat(t, nMov, 1), cents, areas(:)]; %#ok<AGROW>
            end
        end
        F(end + 1, :) = [t, phase, energy, nMov, vidNo, i]; %#ok<AGROW>
        if t >= nextBody
            B(end + 1) = bodies(gs, g, mask, rr, opt, t, phase); %#ok<AGROW>
            nextBody = t + opt.BodyEvery;
        end
        bufT(end + 1) = t; bufG{end + 1} = gs; bufP(end + 1) = phase; %#ok<AGROW>
        old = bufT < t - opt.MoveLag - 1.5;
        bufT(old) = []; bufG(old) = []; bufP(old) = [];
        if mod(i, 5000) == 0
            fprintf('   %s: %d / %d frames (%.0f frames/s)\n', nm, i, nTot, i / toc(t0));
        end
    end
    fprintf('[%d] %s: %d frames, %d real (%.0f%%), %.0f s\n', vidNo, nm, i, nNew, ...
            100 * nNew / max(i, 1), toc(t0));
    if fps >= 8 && nNew / max(i, 1) > 0.9
        fprintf(['   NOTE: almost no duplicates found in a %g fps video. If duplicates ', ...
                 'exist but are not\n         pixel-identical, set ''DupTol'' (e.g. 3).\n'], fps);
    end
    c.F = F; c.M = M; c.B = B;
end


function d = isDuplicate(a, b, tol)
    if tol == 0
        d = isequal(a, b);
    else
        d = max(abs(double(a(:)) - double(b(:)))) <= tol;
    end
end


function [energy, cents, areas] = motion(cur, prev, mask, opt, phase, hp, sh)
    D = cur - prev;
    if opt.LocalContrast                            % relative to local brightness
        D = D ./ max(gauss(cur, opt.BodyBg), 0.05);
    end
    s = 1.4826 * median(abs(D(mask)));             % robust noise level
    s = max(s, 1e-4);
    chg = abs(D) > opt.K * s & mask;
    energy = mean(chg(mask));
    % became darker = animal body arrived. Besides K x noise, require a
    % minimum contrast (fraction of brightness): the dark body passes it,
    % a tail beating in place or a wall reflection does not
    mc = opt.MinContrast;
    if numel(mc) == 2, mc = mc(phase + 1); end    % [dark light]
    dark = D < -max(opt.K * s, mc) & mask;
    dark = bwareaopen(dark, 3);
    lab = bwlabel(imdilate(dark, strel('disk', opt.Merge, 0)));
    lab(~dark) = 0;
    st = regionprops(lab, 'Area', 'Centroid', 'PixelIdxList');
    if isempty(st)
        cents = zeros(0, 2); areas = zeros(0, 1); return
    end
    areas = [st.Area]';
    ma = opt.MinArea;
    if numel(ma) == 2, ma = ma(phase + 1); end    % [dark light]
    keep = areas >= ma;
    % a moving spot must be a DARK OBJECT in the current frame (darker than
    % its surroundings, like a tadpole body). A spot that only got darker
    % because a reflection/highlight faded is not, so it is dropped. This
    % does not depend on body detection, which is unreliable in the dark.
    if opt.MoveNeedsBody && nargin >= 7
        need = max(opt.BodyK * sh, opt.MoveDarkFrac * phaseContrast(opt, phase));
        dk = arrayfun(@(r) -min(hp(r.PixelIdxList)), st);
        keep = keep & dk(:) >= need;
    end
    cents = reshape([st(keep).Centroid], 2, [])';
    areas = areas(keep);
    % never more moving animals than animals (largest spots kept)
    if ~isempty(opt.NAnimals) && numel(areas) > opt.NAnimals
        [~, o] = sort(areas, 'descend');
        o = o(1:opt.NAnimals);
        cents = cents(o, :); areas = areas(o);
    end
end


function [hp, s] = bodyMap(gs, g, mask, opt, phase)
% Dark spots vs. local background, minus fixed structures (rim, scratches).
    hp = localContrast(gs, g, opt) - opt.static{phase + 1};
    s = max(1.4826 * median(abs(hp(mask))), 1e-4);
end


function [P, nRaw] = detectBodies(hp, s, mask, contrast, opt)
% Body centroids. Pieces of one animal (eyes, gut, body) closer than
% BodyMerge px are merged. If more than NAnimals spots are found, only the
% NAnimals darkest are kept (the extra ones are faint false detections).
    bw = hp < -max(opt.BodyK * s, contrast) & mask;
    lab = bwlabel(imdilate(bw, strel('disk', opt.BodyMerge, 0)));
    lab(~bw) = 0;
    st = regionprops(lab, 'Centroid', 'Area', 'PixelIdxList');
    st = st([st.Area] >= opt.BodyMinArea);
    nRaw = numel(st);
    if isempty(st), P = zeros(0, 2); return; end
    strength = arrayfun(@(r) -min(hp(r.PixelIdxList)), st);
    if ~isempty(opt.NAnimals) && nRaw > opt.NAnimals
        [~, o] = sort(strength, 'descend');
        st = st(o(1:opt.NAnimals));
    end
    P = reshape([st.Centroid], 2, [])';
end


function c = phaseContrast(opt, phase)
    c = opt.BodyMinContrast;
    if numel(c) == 2, c = c(phase + 1); end        % [dark light]
end


function b = bodies(gs, g, mask, rr, opt, t, phase)
    [hp, s] = bodyMap(gs, g, mask, opt, phase);
    [P, nRaw] = detectBodies(hp, s, mask, phaseContrast(opt, phase), opt);
    b.t = t; b.phase = phase; b.nBodies = size(P, 1); b.nRaw = nRaw;
    b.shortfall = NaN;
    if ~isempty(opt.NAnimals), b.shortfall = max(0, opt.NAnimals - size(P, 1)); end
    b.positions = P;
    if size(P, 1) >= 2
        Dm = sqrt(bsxfun(@minus, P(:, 1), P(:, 1)') .^ 2 + bsxfun(@minus, P(:, 2), P(:, 2)') .^ 2);
        Dm(1:size(P, 1) + 1:end) = Inf;
        nn = min(Dm, [], 2);
        b.meanNN = mean(nn); b.medianNN = median(nn);
    else
        b.meanNN = NaN; b.medianNN = NaN;
    end
    if isempty(P)
        b.meanRadial = NaN;
    else
        idx = sub2ind(size(rr), round(P(:, 2)), round(P(:, 1)));
        b.meanRadial = mean(rr(idx));
    end
end


% =========================================================================
function bins = makeBins(F, B, opt)
    tEnd = max(F(:, 1));
    edges = 0:opt.BinSec:tEnd + opt.BinSec;
    n = numel(edges) - 1;
    bins = struct('tStart', num2cell(edges(1:n)'));
    bt = [B.t]; bN = [B.nBodies]; bNN = [B.meanNN]; bR = [B.meanRadial];
    bS = [B.shortfall];
    for k = 1:n
        m = F(:, 1) >= edges(k) & F(:, 1) < edges(k + 1);
        e = F(m, 3); mv = F(m, 4); ok = isfinite(e);
        bins(k).clock = '';
        if ~isempty(opt.StartTime)
            bins(k).clock = datestr(opt.StartTime + edges(k) / 86400, 'yyyy-mm-dd HH:MM:SS');
        end
        bins(k).phase = NaN;
        if any(m), bins(k).phase = round(mean(F(m, 2))); end
        bins(k).nFrames = sum(ok);
        bins(k).energy = mean(e(ok));
        bins(k).nMoving = mean(mv(ok));
        bins(k).nMovingMax = max([mv(ok); NaN]);
        bins(k).fracAnyMoving = mean(mv(ok) > 0);
        mb = bt >= edges(k) & bt < edges(k + 1);
        bins(k).nBodies = mean(bN(mb));
        bins(k).meanNN = mean(bNN(mb & isfinite(bNN)));
        bins(k).meanRadial = mean(bR(mb & isfinite(bR)));
        bins(k).fracComplete = mean(bS(mb) == 0);          % snapshots with all animals found
        bins(k).meanNNcomplete = mean(bNN(mb & bS == 0 & isfinite(bNN)));
    end
end


function writeBins(bins, file)
    f = fieldnames(bins);
    fid = fopen(file, 'w');
    fprintf(fid, '%s\n', strjoin(f', ','));
    for k = 1:numel(bins)
        vals = cell(1, numel(f));
        for j = 1:numel(f)
            x = bins(k).(f{j});
            if ischar(x), vals{j} = x; else, vals{j} = num2str(x, '%.6g'); end
        end
        fprintf(fid, '%s\n', strjoin(vals, ','));
    end
    fclose(fid);
end


function plotResults(R, opt)
    b = R.bins; th = [b.tStart] / 3600;
    figure('Color', 'w', 'Name', 'Group activity');
    ys = {[b.energy] * 100, [b.nMoving], [b.fracAnyMoving] * 100, [b.meanNN]};
    yl = {'Changed pixels (% ROI)', 'Animals moving (mean)', 'Time any moving (%)', ...
          'Nearest neighbour (px)'};
    for j = 1:4
        subplot(4, 1, j); hold on
        y = ys{j};
        shadeDark(th, [b.phase], opt.BinSec / 3600, [min(y), max(y)]);
        plot(th, y, 'k', 'LineWidth', 1);
        ylabel(yl{j});
        if j == 4, xlabel('Time (h)'); end
    end
end


function shadeDark(th, ph, w, yr)
    if any(~isfinite(yr)) || yr(1) == yr(2), return; end
    for k = find(ph == 0)
        patch([th(k), th(k) + w, th(k) + w, th(k)], [yr(1), yr(1), yr(2), yr(2)], ...
              [0.85 0.85 0.85], 'EdgeColor', 'none');
    end
end


function previewDetections(vids, nF, mask, rr, opt)
% Show moving spots (red) and bodies (cyan) on sample frame pairs.
    picks = {}; need = [opt.Preview, opt.Preview];      % light, dark
    for k = 1:numel(vids)
        v = VideoReader(vids{k});
        for i = unique(round(linspace(2, nF(k) - 10, 60)))
            [a, b2] = realPair(v, i, opt.DupTol, max(1, round(opt.MoveLag * v.FrameRate)));
            if isempty(a), continue; end
            med = median(double(a(mask)));
            ph = double(med >= opt.PhaseThreshold);
            if need(2 - ph) > 0
                picks{end + 1} = {a, b2, ph, sprintf('%s fr %d', shortName(vids{k}), i)}; %#ok<AGROW>
                need(2 - ph) = need(2 - ph) - 1;
            end
            if all(need == 0), break; end
        end
        if all(need == 0), break; end
    end
    n = numel(picks);
    figure('Color', 'w', 'Name', 'Detection preview (red: moving, cyan: bodies)');
    for j = 1:n
        a = double(picks{j}{1}); b2 = double(picks{j}{2});
        ga = a / max(median(a(mask)), 1); gb = b2 / max(median(b2(mask)), 1);
        sa = gauss(ga, opt.Sigma); sb = gauss(gb, opt.Sigma);
        bb = bodies(sb, gb, mask, rr, opt, 0, picks{j}{3});
        [hpb, shb] = bodyMap(sb, gb, mask, opt, picks{j}{3});
        [~, cents] = motion(sb, sa, mask, opt, picks{j}{3}, hpb, shb);
        subplot(2, ceil(n / 2), j);
        disp8 = mat2gray(gb, [prctile_(gb(mask), 1), prctile_(gb(mask), 99.5)]);
        imshow(disp8); hold on
        th = linspace(0, 2 * pi, 200);
        plot(opt.ROI(1) + opt.ROI(3) * cos(th), opt.ROI(2) + opt.ROI(3) * sin(th), 'y');
        if ~isempty(bb.positions)
            plot(bb.positions(:, 1), bb.positions(:, 2), 'co', 'MarkerSize', 8);
        end
        if ~isempty(cents)
            plot(cents(:, 1), cents(:, 2), 'r+', 'MarkerSize', 10, 'LineWidth', 1.5);
        end
        title({sprintf('%s: %d moving, %d bodies', ternary(picks{j}{3}, 'LIGHT', 'DARK'), ...
               size(cents, 1), bb.nBodies), picks{j}{4}}, 'Interpreter', 'none', 'FontSize', 8);
    end
end


function [a, b] = realPair(v, i, tol, lagFrames)
% Frame i and the frame MoveLag later (or the next one that is not a
% duplicate of frame i).
    a = toGray(read(v, i)); b = [];
    for j = i + lagFrames:min(i + lagFrames + 15, numFrames(v))
        c = toGray(read(v, j));
        if ~isDuplicate(c, a, tol), b = c; return; end
    end
    a = [];
end


% =========================================================================
function vids = listVideos(videos)
    if ischar(videos) && exist(videos, 'dir')
        L = dir(fullfile(videos, '*.avi'));
        names = {L.name};
        names = names(~strncmp(names, '._', 2));
        vids = fullfile(videos, names(naturalOrder(names)));
    elseif ischar(videos)
        vids = {videos};
    else
        vids = cellstr(videos);
    end
    if isempty(vids), error('groupActivity:none', 'No videos found.'); end
end


function f = readOne(file, i)
    v = VideoReader(file);
    f = read(v, i);
end


function n = numFrames(v)
    try, n = v.NumFrames; catch, n = v.NumberOfFrames; end
end


function g = toGray(f)
    if size(f, 3) == 3, f = f(:, :, 1); end
    g = f;
end


function out = gauss(I, s)
    if s <= 0, out = I; return; end
    h = fspecial('gaussian', 2 * ceil(3 * s) + 1, s);
    out = imfilter(I, h, 'replicate');
end


function roi = drawRoi(img)
    figure('Name', 'Draw a circle centred on the dish, then double-click it');
    imshow(img, []);
    title(['Drag a circle centred on the dish (water area). With clicks, its radius is ', ...
           'later set from the clicked animals; double-click it when done']);
    h = drawcircle('Color', 'y');
    wait(h);
    roi = [h.Center, h.Radius];
    close(gcf);
end


function S = array2struct(A, names)
    S = struct();
    for j = 1:numel(names)
        if isempty(A), S.(names{j}) = []; else, S.(names{j}) = A(:, j); end
    end
end


function thr = twoCluster(x)
    x = x(isfinite(x));
    thr = (min(x) + max(x)) / 2;
    for it = 1:100
        lo = x(x < thr); hi = x(x >= thr);
        if isempty(lo) || isempty(hi), break; end
        t2 = (mean(lo) + mean(hi)) / 2;
        if abs(t2 - thr) < 1e-9, break; end
        thr = t2;
    end
end


function q = prctile_(x, p)
    x = sort(x(:)); q = x(max(1, min(numel(x), round(p / 100 * numel(x)))));
end


function order = naturalOrder(names)
    nums = nan(numel(names), 1);
    for i = 1:numel(names)
        tok = regexp(names{i}, '\d+', 'match');
        if ~isempty(tok), nums(i) = str2double(tok{end}); end
    end
    if any(isnan(nums)) || numel(unique(nums)) < numel(nums)
        [~, order] = sort(names);
    else
        [~, order] = sort(nums);
    end
end


function s = shortName(f)
    [~, s] = fileparts(f);
end


function out = ternary(c, a, b)
    if c, out = a; else, out = b; end
end


% =========================================================================
% seeding (clicking animals) and calibration
% =========================================================================
function B = emptyBodies()
    B = struct('t', {}, 'phase', {}, 'nBodies', {}, 'nRaw', {}, 'shortfall', {}, ...
               'positions', {}, 'meanNN', {}, 'medianNN', {}, 'meanRadial', {});
end


function seedFrames(vids, cum, gIdx, b, mask, opt, seedFile, nF, fps)
% Show opt.Seed light and opt.Seed dark frames spread over the recording,
% full frame; the user clicks every tadpole (see clickFrame for controls).
% Saved to seeds.mat after every frame (added to an existing file).
    S = struct('video', {}, 'frame', {}, 'phase', {}, 'points', {});
    if exist(seedFile, 'file'), tmp = load(seedFile); S = tmp.S; end
    total = 0;
    for ph = [1 0]
        sel = find((b >= opt.PhaseThreshold) == ph);
        if isempty(sel), continue; end
        pick = sel(unique(round(linspace(1, numel(sel), min(opt.Seed, numel(sel))))));
        for j = pick
            k = find(cum < gIdx(j), 1, 'last');
            i = gIdx(j) - cum(k);
            if any(strcmp({S.video}, vids{k}) & [S.frame] == i)
                fprintf('  %s frame %d: already clicked, skipped\n', ternary(ph, 'light', 'dark'), i);
                continue                                       % continue where you stopped
            end
            offs = [-3 -2 -1 -0.5 0 0.5 1 2 3];                % seconds around the frame
            Fs = cell(size(offs));
            for q = 1:numel(offs)
                fi = min(max(i + round(offs(q) * fps(k)), 1), nF(k));
                Fs{q} = double(toGray(readOne(vids{k}, fi)));
            end
            ttl = sprintf('%s frame %d of %s  (%d/%d)', ternary(ph, 'LIGHT', 'DARK'), i, ...
                          shortName(vids{k}), find(pick == j), numel(pick));
            [pts, status] = clickFrame(Fs, offs, mask, opt.ROI, ttl, ph == 0);
            if strcmp(status, 'quit')
                fprintf(['  Click session stopped. %d frames saved in %s; run ''Seed'' again ', ...
                         'to continue.\n'], numel(S), seedFile);
                return
            elseif strcmp(status, 'skip')
                fprintf('  %s frame %d: skipped\n', ternary(ph, 'light', 'dark'), i);
                continue
            end
            S(end + 1).video = vids{k}; %#ok<AGROW>
            S(end).frame = i; S(end).phase = ph; S(end).points = pts;
            save(seedFile, 'S');
            total = total + 1;
            fprintf('  %s frame %d: %d animals clicked\n', ternary(ph, 'light', 'dark'), ...
                    i, size(pts, 1));
        end
    end
    fprintf('Saved %d new seed frames (%d in total) to %s\n', total, numel(S), seedFile);
end


function [pts, status, isFalse] = clickFrame(Fs, offs, mask, roi, ttl, isDark, dets, lagSec)
% Interactive clicking of animals on the main frame (offset 0 of Fs).
%   left click      add animal            right click   remove nearest
%   Backspace       undo last             Up / Down     brighter / darker
%   C               contrast enhancement on/off
%   Left / Right    step through the frames -3 ... +3 s (clicking only on
%                   the main frame, 0 s; Home returns to it)
%   P               play the -3 ... +3 s sequence as a loop (P again stops)
%   Space           jump between the main frame and +2 s
%   M               mark moving animals red (darker now than 2 s before or
%                   after, i.e. an animal that is here only now)
%   scroll wheel    zoom at cursor        + / -  zoom   R  reset view
%   Enter           done (save)           Esc   skip this frame
%   Q / close window   stop the click session (frames done so far are kept)
    % check mode (dets given): detections are shown as red crosses; click a
    % cross to mark it FALSE (grey x), click a moving animal without a cross
    % to mark it MISSED (green circle). Otherwise: seed mode (click animals).
    if nargin < 7, dets = zeros(0, 2); checkMode = false; else, checkMode = true; end
    if nargin < 8, lagSec = 1; end
    [~, cLag] = min(abs(offs + lagSec));          % the comparison frame (-lagSec)
    isFalse = false(size(dets, 1), 1);
    pts = zeros(0, 2); status = 'skip';
    gam = 1; useEnh = isDark; overlay = false; playing = false; tmr = [];
    c0 = find(offs == 0, 1); ci = c0;
    A = Fs{c0};
    [~, iB] = min(abs(offs - 2)); [~, iC] = min(abs(offs + 2));

    % motion map: spots DARKER now than 2 s before or after
    nrm = @(X) gauss(X / max(median(X(mask)), 1), 1.5);
    sA = nrm(A); sB = nrm(Fs{iB}); sC = nrm(Fs{iC});
    D = max(sB - sA, sC - sA);
    sN = 1.4826 * median(abs(sA(mask) - sB(mask)));
    [xx, yy] = meshgrid(1:size(A, 2), 1:size(A, 1));
    near = hypot(xx - roi(1), yy - roi(2)) <= 1.25 * roi(3);
    M = bwareaopen(D > 8 * max(sN, 1e-4) & near, 15);

    fig = figure('Name', 'Click the tadpoles', 'NumberTitle', 'off', 'Units', 'normalized', ...
                 'Position', [0.03 0.05 0.9 0.88], 'KeyPressFcn', @onKey, ...
                 'WindowScrollWheelFcn', @onScroll, 'CloseRequestFcn', @onClose);
    ax = axes('Parent', fig, 'Position', [0.01 0.01 0.98 0.86]);
    hImg = image(ax, render());
    axis(ax, 'image'); axis(ax, 'off'); hold(ax, 'on');
    limAll = [get(ax, 'XLim'); get(ax, 'YLim')];
    th = linspace(0, 2 * pi, 200);
    % overlays must not catch clicks ('PickableParts' none)
    plot(ax, roi(1) + roi(3) * cos(th), roi(2) + roi(3) * sin(th), 'y--', 'PickableParts', 'none');
    hPts = plot(ax, NaN, NaN, 'r+', 'MarkerSize', 14, 'LineWidth', 1.5, 'PickableParts', 'none');
    hDet = plot(ax, NaN, NaN, 'r+', 'MarkerSize', 18, 'LineWidth', 2, 'PickableParts', 'none');
    hFal = plot(ax, NaN, NaN, 'x', 'Color', [0.65 0.65 0.65], 'MarkerSize', 18, ...
                'LineWidth', 2, 'PickableParts', 'none');
    if checkMode
        set(hPts, 'Marker', 'o', 'LineStyle', 'none', 'Color', [0 0.9 0], 'MarkerSize', 16);
    end
    set(hImg, 'ButtonDownFcn', @onClick);
    set(ax, 'ButtonDownFcn', @onClick);
    redraw();
    uiwait(fig);
    stopPlay();
    if isvalid(fig), delete(fig); end

    function rgb = render()
        X = Fs{ci};
        g = X / max(median(X(mask)), 1);
        lo = prctile_(g(mask), 0.5); hi = prctile_(g(mask), 99.5);
        d = min(max((g - lo) / max(hi - lo, eps), 0), 1);
        if useEnh, d = adapthisteq(d); end
        d = d .^ gam;
        rgb = repmat(d, [1 1 3]);
        if overlay && ci == c0
            r = rgb(:, :, 1); r(M) = 1; rgb(:, :, 1) = r;
            for c = 2:3, ch = rgb(:, :, c); ch(M) = ch(M) * 0.4; rgb(:, :, c) = ch; end
        end
    end

    function redraw()
        if ~isvalid(fig), return; end
        set(hImg, 'CData', render());
        set(hPts, 'XData', pts(:, 1), 'YData', pts(:, 2));
        set(hDet, 'XData', dets(~isFalse, 1), 'YData', dets(~isFalse, 2));
        set(hFal, 'XData', dets(isFalse, 1), 'YData', dets(isFalse, 2));
        mainCol = [1 0 0]; if checkMode, mainCol = [0 0.9 0]; end
        if ci == c0
            set(hPts, 'Color', mainCol, 'LineWidth', 1.5);
            shown = 'MAIN frame (0 s)';
        else
            set(hPts, 'Color', 0.5 + 0.5 * mainCol, 'LineWidth', 0.5);   % faint guide
            shown = sprintf('%+.1f s  (clicking off; Home = main frame)', offs(ci));
        end
        if playing, shown = [shown, '  - PLAYING (P = stop)']; end
        if checkMode
            head = sprintf(['%s  |  %d crosses: %d marked FALSE (grey x)  |  %d MISSED movers ', ...
                            '(green o)  |  showing %s'], ttl, size(dets, 1), sum(isFalse), ...
                           size(pts, 1), shown);
            help1 = sprintf(['RULE: moving = the BODY moved between %+.1f s (press B) and 0 s. ', ...
                     'Click a + that did not -> grey x. Click a body that moved but has no + ', ...
                     '-> green o (right-click removes). Resting animals: nothing to do.'], -lagSec);
        else
            head = sprintf('%s   |   %d animals clicked   |   showing %s', ttl, size(pts, 1), shown);
            help1 = '';
        end
        title(ax, {head, help1, ...
            ['click = add, right-click = remove, Backspace = undo  |  Up/Down = brightness, ', ...
             'C = contrast  |  Left/Right = step -3...+3 s, P = play loop, Space = +2 s, B = -1 s  |  ', ...
             'M = moving animals  |  wheel = zoom, R = reset  |  Enter = done, Esc = skip, Q = stop']}, ...
             'Interpreter', 'none', 'FontSize', 10);
        drawnow;
    end

    function onClick(~, ~)
        if ci ~= c0 || playing, return; end
        cp = get(ax, 'CurrentPoint'); x = cp(1, 1); y = cp(1, 2);
        if strcmp(get(fig, 'SelectionType'), 'alt')
            if ~isempty(pts)
                [dmin, q] = min(hypot(pts(:, 1) - x, pts(:, 2) - y));
                if dmin < 20, pts(q, :) = []; end
            end
        else
            dd = Inf;
            if checkMode && ~isempty(dets)
                [dd, q] = min(hypot(dets(:, 1) - x, dets(:, 2) - y));
            end
            if dd <= 15
                isFalse(q) = ~isFalse(q);           % toggle false / correct
            else
                pts(end + 1, :) = [x, y];
            end
        end
        redraw();
    end

    function onKey(~, ev)
        if any(strcmp(ev.Character, {'+', '-'}))     % works on any keyboard layout
            zoomAt(mean(get(ax, 'XLim')), mean(get(ax, 'YLim')), ternary(ev.Character == '+', 0.8, 1.25));
            return
        end
        switch ev.Key
            case 'uparrow',    gam = gam * 0.8;
            case 'downarrow',  gam = gam / 0.8;
            case 'c',          useEnh = ~useEnh;
            case 'rightarrow', stopPlay(); ci = min(ci + 1, numel(Fs));
            case 'leftarrow',  stopPlay(); ci = max(ci - 1, 1);
            case 'home',       stopPlay(); ci = c0;
            case 'space',      stopPlay(); if ci == c0, ci = iB; else, ci = c0; end
            case 'b',          stopPlay(); if ci == c0, ci = cLag; else, ci = c0; end
            case 'p'
                if playing, stopPlay(); ci = c0; else, startPlay(); end
            case 'm',          overlay = ~overlay;
            case 'backspace',  if ~isempty(pts), pts(end, :) = []; end
            case 'r',          set(ax, 'XLim', limAll(1, :), 'YLim', limAll(2, :));
            case 'return',     status = 'done'; uiresume(fig); return
            case 'escape',     status = 'skip'; uiresume(fig); return
            case 'q',          status = 'quit'; uiresume(fig); return
            otherwise,         return
        end
        redraw();
    end

    function startPlay()
        playing = true;
        tmr = timer('ExecutionMode', 'fixedSpacing', 'Period', 0.3, ...
                    'TimerFcn', @(~, ~) advance());
        start(tmr);
    end

    function advance()
        if ~isvalid(fig), stopPlay(); return; end
        ci = mod(ci, numel(Fs)) + 1;
        redraw();
    end

    function stopPlay()
        playing = false;
        if ~isempty(tmr) && isvalid(tmr)
            stop(tmr); delete(tmr);
        end
        tmr = [];
    end

    function onScroll(~, ev)
        cp = get(ax, 'CurrentPoint');
        zoomAt(cp(1, 1), cp(1, 2), 1.25 ^ ev.VerticalScrollCount);
    end

    function zoomAt(x, y, f)
        xl = get(ax, 'XLim'); yl = get(ax, 'YLim');
        w = min(diff(xl) * f, diff(limAll(1, :))); h = min(diff(yl) * f, diff(limAll(2, :)));
        x0 = min(max(x - (x - xl(1)) * f, limAll(1, 1)), limAll(1, 2) - w);
        y0 = min(max(y - (y - yl(1)) * f, limAll(2, 1)), limAll(2, 2) - h);
        set(ax, 'XLim', [x0, x0 + w], 'YLim', [y0, y0 + h]);
    end

    function onClose(~, ~)
        status = 'quit';
        stopPlay();
        uiresume(fig);
    end
end


function roi = roiFromClicks(seedFile, rough, margin)
% Analysis circle: centre of the drawn circle, radius = farthest clicked
% animal + margin. Prints the largest distances so a stray click is visible.
    tmp = load(seedFile); S = keepExisting(tmp.S, 'seed');
    P = vertcat(S.points);
    if size(P, 1) < 10
        roi = rough; return
    end
    d = sort(hypot(P(:, 1) - rough(1), P(:, 2) - rough(2)), 'descend');
    roi = [rough(1), rough(2), d(1) + margin];
    fprintf(['Analysis circle from %d clicked animals: radius %.0f px (drawn circle %.0f px). ', ...
             'Largest click distances: %s\n'], size(P, 1), roi(3), rough(3), ...
            mat2str(round(d(1:min(5, end))')));
    if numel(d) >= 2 && d(1) - d(2) > 15
        fprintf(['  NOTE: the farthest click lies %.0f px beyond the next one; if it was a ', ...
                 'mis-click (e.g. on a reflection),\n        re-run ''Seed'' for that frame or ', ...
                 'pass ''ROI'' explicitly.\n'], d(1) - d(2));
    end
end


function [opt, cal] = calibrateFromSeeds(seedFile, mask, opt)
% Choose the body contrast per phase that best matches the clicked animals.
% Accuracy is reported by leave-one-frame-out cross-validation (each frame
% is scored with a setting chosen on the OTHER frames), so it is not
% inflated by tuning on the same frames.
    tmp = load(seedFile); S = tmp.S;
    S = keepExisting(S, 'seed');
    cands = 0.05:0.025:0.6;
    names = {'dark', 'light'};
    animalC = [NaN NaN];                           % typical animal contrast [dark light]
    cal = struct('phase', {}, 'nFrames', {}, 'contrast', {}, 'animalContrast', {}, ...
                 'clicksOutside', {}, 'hitRate', {}, ...
                 'falsePerFrame', {}, 'posError', {}, 'clicked', {}, 'found', {});
    fprintf('Calibration from %d seed frames (match radius %d px):\n', numel(S), opt.MatchRadius);
    for ph = [0 1]
        Sp = S([S.phase] == ph);
        if isempty(Sp), continue; end
        n = numel(Sp);
        TP = zeros(n, numel(cands)); FP = TP; FN = TP; ER = TP; nOut = zeros(n, 1); nAll = nOut;
        for j = 1:n
            f = double(toGray(readOne(Sp(j).video, Sp(j).frame)));
            g = f / max(median(f(mask)), 1);
            gs = gauss(g, opt.Sigma);
            [hp, s] = bodyMap(gs, g, mask, opt, ph);
            clicks = Sp(j).points;
            nAll(j) = size(clicks, 1);
            inR = mask(sub2ind(size(mask), min(max(round(clicks(:, 2)), 1), size(mask, 1)), ...
                                           min(max(round(clicks(:, 1)), 1), size(mask, 2))));
            nOut(j) = sum(~inR);
            clicks = clicks(inR, :);              % clicks outside the ROI / on the speaker are ignored
            for c = 1:numel(cands)
                P = detectBodies(hp, s, mask, cands(c), opt);
                [tp, fp, fn, er] = matchPoints(P, clicks, opt.MatchRadius);
                TP(j, c) = tp; FP(j, c) = fp; FN(j, c) = fn; ER(j, c) = er;
            end
        end
        f1 = @(rows) 2 * sum(TP(rows, :), 1) ./ max(2 * sum(TP(rows, :), 1) + ...
                     sum(FP(rows, :), 1) + sum(FN(rows, :), 1), 1);
        [~, best] = max(f1(1:n));
        % cross-validated accuracy
        tp = 0; fp = 0; fn = 0; er = [];
        for j = 1:n
            others = setdiff(1:n, j);
            if isempty(others), cj = best; else, [~, cj] = max(f1(others)); end
            tp = tp + TP(j, cj); fp = fp + FP(j, cj); fn = fn + FN(j, cj);
            if TP(j, cj) > 0, er(end + 1) = ER(j, cj); end %#ok<AGROW>
        end
        r.phase = names{ph + 1}; r.nFrames = n; r.contrast = cands(best);
        r.hitRate = tp / max(tp + fn, 1); r.falsePerFrame = fp / n;
        r.posError = mean(er); r.clicked = (tp + fn) / n; r.found = (tp + fp) / n;
        r.animalContrast = medClickContrast(Sp, mask, opt, ph);
        r.clicksOutside = sum(nOut) / max(sum(nAll), 1);
        animalC(ph + 1) = r.animalContrast;
        cal(end + 1) = r; %#ok<AGROW>
        fprintf(['  %-5s: %d frames, contrast %.3f -> found %.0f%% of clicked animals, ', ...
                 '%.1f false detections/frame, position error %.1f px (cross-validated)\n'], ...
                r.phase, n, r.contrast, 100 * r.hitRate, r.falsePerFrame, r.posError);
        if sum(nOut) > 0
            fprintf(['         %d of %d clicked animals (%.0f%%) were outside the analysis area ', ...
                     '(on the wall / speaker): %.1f per frame\n'], sum(nOut), sum(nAll), ...
                    100 * r.clicksOutside, sum(nOut) / n);
        end
        % how hits and false detections change with the threshold (all seed frames)
        show = unique([best, find(abs(cands - 0.1) < 1e-9 | abs(cands - 0.15) < 1e-9 | ...
                      abs(cands - 0.2) < 1e-9 | abs(cands - 0.3) < 1e-9 | abs(cands - 0.4) < 1e-9)]);
        fprintf('         threshold:');  fprintf(' %6.3f', cands(show)); fprintf('\n');
        fprintf('         found    :');  fprintf(' %5.0f%%', 100 * sum(TP(:, show), 1) ./ max(sum(TP(:, show) + FN(:, show), 1), 1)); fprintf('\n');
        fprintf('         false/fr :');  fprintf(' %6.2f', sum(FP(:, show), 1) / n); fprintf('\n');
        if numel(opt.BodyMinContrast) == 1
            opt.BodyMinContrast = [opt.BodyMinContrast, opt.BodyMinContrast];
        end
        if isfield(opt, 'userContrast') && opt.userContrast
            [~, cu] = min(abs(cands - opt.BodyMinContrast(ph + 1)));
            fprintf(['         using YOUR contrast %.3f: found %.0f%% of clicked animals, ', ...
                     '%.2f false detections/frame\n'], opt.BodyMinContrast(ph + 1), ...
                    100 * sum(TP(:, cu)) / max(sum(TP(:, cu) + FN(:, cu)), 1), sum(FP(:, cu)) / n);
        else
            opt.BodyMinContrast(ph + 1) = cands(best);
        end
    end
    % Make 'moving' equally strict in light and dark: scale the motion
    % threshold by how visible the animals are in each phase. The light
    % value (MinContrast) is kept; the dark value is scaled.
    if all(isfinite(animalC)) && numel(opt.MinContrast) == 1 && opt.ScaleMotion
        ratio = animalC(1) / animalC(2);
        opt.MinContrast = [opt.MinContrast * ratio, opt.MinContrast];
        fprintf(['  Animal contrast: light %.2f, dark %.2f -> motion threshold dark %.3f, ', ...
                 'light %.3f\n'], animalC(2), animalC(1), opt.MinContrast(1), opt.MinContrast(2));
    end
end


function c = medClickContrast(Sp, mask, opt, ph)
% Median darkness of the clicked animals vs. their surroundings (same
% measure as body detection), i.e. how visible an animal is in this phase.
    v = [];
    for j = 1:numel(Sp)
        f = double(toGray(readOne(Sp(j).video, Sp(j).frame)));
        g = f / max(median(f(mask)), 1);
        hp = bodyMap(gauss(g, opt.Sigma), g, mask, opt, ph);
        for q = 1:size(Sp(j).points, 1)
            x = round(Sp(j).points(q, 1)); y = round(Sp(j).points(q, 2));
            w = round(4 * opt.BodyScale);
            r1 = max(1, y - w):min(size(hp, 1), y + w); c1 = max(1, x - w):min(size(hp, 2), x + w);
            if mask(min(max(y, 1), end), min(max(x, 1), end))
                v(end + 1) = -min(min(hp(r1, c1))); %#ok<AGROW>
            end
        end
    end
    c = median(v);
end


function [tp, fp, fn, err] = matchPoints(P, C, radius)
% Greedy one-to-one matching of detections P to clicks C within radius.
    tp = 0; err = 0;
    if isempty(P) || isempty(C)
        fp = size(P, 1); fn = size(C, 1); return
    end
    D = sqrt(bsxfun(@minus, P(:, 1), C(:, 1)') .^ 2 + bsxfun(@minus, P(:, 2), C(:, 2)') .^ 2);
    e = [];
    while true
        [m, idx] = min(D(:));
        if ~isfinite(m) || m > radius, break; end
        [i, j] = ind2sub(size(D), idx);
        tp = tp + 1; e(end + 1) = m; %#ok<AGROW>
        D(i, :) = Inf; D(:, j) = Inf;
    end
    fp = size(P, 1) - tp; fn = size(C, 1) - tp;
    if ~isempty(e), err = mean(e); end
end


function key = settingsKey(opt)
% Settings that change the per-video results (cache is redone if they change).
    key = [opt.ROI(:)', opt.K, opt.MinContrast(:)', opt.MinArea(:)', opt.Merge, opt.Sigma, ...
           opt.BodyEvery, opt.BodyK, opt.BodyMinArea, opt.BodyBg, opt.BodyMerge, ...
           opt.BodyMinContrast(:)', opt.DupTol, opt.PhaseThreshold, opt.ExcludeDark, ...
           opt.ExcludeMinArea, opt.ExcludeGrow, numel(opt.NAnimals), opt.NAnimals(:)', opt.MaxFrames, ...
           opt.MoveNeedsBody, opt.MoveDarkFrac, opt.LocalContrast, opt.extraSig, opt.MoveLag];
end


function c = localContrast(gs, g, opt)
% How much darker (negative) or brighter than the local background, as a
% fraction of the LOCAL brightness (or of the dish median if LocalContrast
% is off).
    bg = gauss(g, opt.BodyBg);
    if opt.LocalContrast
        c = (gs - bg) ./ max(bg, 0.05);
    else
        c = gs - bg;
    end
end


function polys = drawExclusions(img, mask, roi, hot)
% Click polygons over areas to leave out, on the average image of the
% (dark) phase. Dots: body detections in frames sampled over the whole
% recording (blue = dark, orange = light) - a dense cluster at a fixed
% place is a fixed structure, not an animal. Red tint = already excluded.
    polys = {};
    lo = prctile_(img(mask), 0.5); hi = prctile_(img(mask), 99.5);
    d = adapthisteq(min(max((img - lo) / max(hi - lo, eps), 0), 1));
    rgb = repmat(d, [1 1 3]);
    [xx, yy] = meshgrid(1:size(img, 2), 1:size(img, 1));
    out = hypot(xx - roi(1), yy - roi(2)) <= roi(3) & ~mask;
    r = rgb(:, :, 1); r(out) = min(1, r(out) * 0.5 + 0.5); rgb(:, :, 1) = r;
    fig = figure('Name', 'Areas to exclude', 'NumberTitle', 'off', 'Units', 'normalized', ...
                 'Position', [0.05 0.05 0.85 0.85]);
    imshow(rgb, 'InitialMagnification', 'fit'); hold on
    th = linspace(0, 2 * pi, 200);
    plot(roi(1) + roi(3) * cos(th), roi(2) + roi(3) * sin(th), 'y--');
    if ~isempty(hot)
        dk = hot(:, 3) == 0;
        plot(hot(dk, 1), hot(dk, 2), '.', 'Color', [0.3 0.6 1], 'MarkerSize', 10);
        plot(hot(~dk, 1), hot(~dk, 2), '.', 'Color', [1 0.6 0.1], 'MarkerSize', 10);
    end
    while true
        title({'Click the corners of an area to EXCLUDE (Backspace = undo corner), then press ENTER to close it.', ...
               'Press ENTER without clicking to finish.  (dots = detections over the night: a dense', ...
               'cluster at a fixed place is a structure, not animals; red tint = already excluded)'});
        % one click at a time, so each corner shows up immediately
        x = []; y = []; hl = [];
        while true
            [xi, yi, btn] = ginput(1);
            if isempty(xi) || isempty(btn) || btn == 13, break; end     % Enter
            if btn == 8 && ~isempty(x)                                  % Backspace: undo
                x(end) = []; y(end) = [];
            elseif btn ~= 8
                x(end + 1) = xi; y(end + 1) = yi; %#ok<AGROW>
            end
            if ~isempty(hl) && all(isvalid(hl)), delete(hl); end
            hl = plot(x, y, 'r-o', 'LineWidth', 1.5, 'MarkerSize', 6, 'MarkerFaceColor', 'r');
        end
        if ~isempty(hl) && all(isvalid(hl)), delete(hl); end
        if numel(x) < 3, break; end
        fill(x, y, 'r', 'FaceAlpha', 0.3, 'EdgeColor', 'r');
        polys{end + 1} = [x(:), y(:)]; %#ok<AGROW>
        fprintf('  area %d: %d corners\n', numel(polys), numel(x));
    end
    if isvalid(fig), close(fig); end
end


% =========================================================================
% check of the movement detection
% =========================================================================
function checkMotion(vids, cum, gIdx, b, mask, opt, nF, fps, outFile)
    C = emptyCheck();
    if exist(outFile, 'file')
        tmp = load(outFile);
        if isfield(tmp.C, 'dets')
            C = tmp.C;
        else
            old = strrep(outFile, '.mat', '_old.mat');
            movefile(outFile, old);
            fprintf(['  Earlier check results without positions moved to %s; ', ...
                     'starting a new check.\n'], old);
        end
    end
    for ph = [0 1]
        sel = find((b >= opt.PhaseThreshold) == ph);
        if isempty(sel), continue; end
        % frames between those used for seeding
        pos = linspace(1, numel(sel), opt.CheckMotion + 1);
        pick = sel(unique(round((pos(1:end - 1) + pos(2:end)) / 2)));
        for j = pick
            k = find(cum < gIdx(j), 1, 'last');
            i = gIdx(j) - cum(k);
            if any(strcmp({C.video}, vids{k}) & [C.frame] == i), continue; end
            A = double(toGray(readOne(vids{k}, i)));
            P = comparisonFrame(vids{k}, i, A, opt, fps(k));
            if isempty(P), continue; end
            gA = A / max(median(A(mask)), 1); gP = P / max(median(P(mask)), 1);
            sA = gauss(gA, opt.Sigma); sP = gauss(gP, opt.Sigma);
            if opt.MoveNeedsBody
                [hp, sh] = bodyMap(sA, gA, mask, opt, ph);
                [~, cents] = motion(sA, sP, mask, opt, ph, hp, sh);
            else
                [~, cents] = motion(sA, sP, mask, opt, ph);
            end
            offs = [-3 -2 -1 -0.5 0 0.5 1 2 3];
            Fs = cell(size(offs));
            for q = 1:numel(offs)
                Fs{q} = double(toGray(readOne(vids{k}, min(max(i + round(offs(q) * fps(k)), 1), nF(k)))));
            end
            ttl = sprintf('CHECK %s frame %d of %s', ternary(ph, 'LIGHT', 'DARK'), i, shortName(vids{k}));
            [missed, status, isF] = clickFrame(Fs, offs, mask, opt.ROI, ttl, ph == 0, cents, opt.MoveLag);
            if strcmp(status, 'quit'), break; end
            if strcmp(status, 'skip'), continue; end
            e = emptyCheck();
            e(1).video = vids{k}; e.frame = i; e.phase = ph; e.nDet = size(cents, 1);
            e.nFalse = sum(isF); e.nMissed = size(missed, 1);
            e.dets = cents; e.isFalse = isF(:); e.missed = missed; e.fps = fps(k);
            C(end + 1) = e; %#ok<AGROW>
            save(outFile, 'C');
            fprintf('  %s frame %d: %d crosses, %d false, %d missed\n', ternary(ph, 'light', 'dark'), ...
                    i, size(cents, 1), sum(isF), size(missed, 1));
        end
        if exist('status', 'var') && strcmp(status, 'quit'), break; end
    end
    summariseMotionCheck(outFile);
end


function M = summariseMotionCheck(file)
    tmp = load(file); C = tmp.C;
    names = {'dark', 'light'};
    M = struct('phase', {}, 'nFrames', {}, 'precision', {}, 'recall', {}, ...
               'nDet', {}, 'nFalse', {}, 'nMissed', {});
    if isempty(C), return; end
    fprintf('Movement check (%s):\n', file);
    for ph = [0 1]
        c = C([C.phase] == ph);
        if isempty(c), continue; end
        nD = sum([c.nDet]); nF = sum([c.nFalse]); nM = sum([c.nMissed]);
        m.phase = names{ph + 1}; m.nFrames = numel(c);
        m.precision = (nD - nF) / max(nD, 1);
        m.recall = (nD - nF) / max(nD - nF + nM, 1);
        m.nDet = nD; m.nFalse = nF; m.nMissed = nM;
        M(end + 1) = m; %#ok<AGROW>
        fprintf(['  %-5s: %d frames, %d crosses -> %.0f%% are real moving animals; ', ...
                 '%.0f%% of moving animals were found (%d missed)\n'], m.phase, m.nFrames, nD, ...
                100 * m.precision, 100 * m.recall, nM);
    end
end


function C = emptyCheck()
    C = struct('video', {}, 'frame', {}, 'phase', {}, 'nDet', {}, 'nFalse', {}, ...
               'nMissed', {}, 'dets', {}, 'isFalse', {}, 'missed', {}, 'fps', {});
end


function P = comparisonFrame(video, i, A, opt, fps)
% The frame MoveLag s before frame i (stepping further back if it is a
% duplicate of frame i).
    P = [];
    i0 = i - max(1, round(opt.MoveLag * fps));
    for d = 0:15
        if i0 - d < 1, return; end
        c = double(toGray(readOne(video, i0 - d)));
        if ~isDuplicate(c, A, opt.DupTol), P = c; return; end
    end
end


function [opt, cal] = calibrateMotion(file, mask, opt)
% Movement threshold per phase from the movement check: the true moving
% animals of each checked frame are the correct crosses plus the animals
% you marked as missed. Leave-one-frame-out cross-validation as for bodies.
    tmp = load(file); C = tmp.C;
    if isfield(C, 'video'), C = keepExisting(C, 'movement check'); end
    cal = struct('phase', {}, 'nFrames', {}, 'contrast', {}, 'hitRate', {}, ...
                 'falsePerFrame', {}, 'precision', {}, 'posError', {}, 'clicked', {}, ...
                 'found', {}, 'animalContrast', {}, 'clicksOutside', {});
    if ~isfield(C, 'dets') || isempty(C), return; end
    cands = 0.02:0.02:0.6;                      % darkening threshold
    areas = round([15 25 40 60 90 130] * opt.BodyScale ^ 2);   % min. size of the moving spot (px)
    nA = numel(areas);
    names = {'dark', 'light'};
    if numel(opt.MinContrast) == 1, opt.MinContrast = [1 1] * opt.MinContrast; end
    if numel(opt.MinArea) == 1, opt.MinArea = [1 1] * opt.MinArea; end
    fprintf('Movement calibration from the check (moving = body moved within %g s):\n', opt.MoveLag);
    for ph = [0 1]
        Cp = C([C.phase] == ph);
        if numel(Cp) < 2, continue; end
        n = numel(Cp);
        TP = zeros(n, numel(cands) * nA); FP = TP; FN = TP;
        for j = 1:n
            A = double(toGray(readOne(Cp(j).video, Cp(j).frame)));
            P = comparisonFrame(Cp(j).video, Cp(j).frame, A, opt, Cp(j).fps);
            if isempty(P), continue; end
            gA = A / max(median(A(mask)), 1); gP = P / max(median(P(mask)), 1);
            sA = gauss(gA, opt.Sigma); sP = gauss(gP, opt.Sigma);
            [hp, sh] = bodyMap(sA, gA, mask, opt, ph);
            T = [Cp(j).dets(~Cp(j).isFalse, :); Cp(j).missed];
            for c = 1:numel(cands)
                for a = 1:nA
                    o2 = opt; o2.MinContrast(ph + 1) = cands(c); o2.MinArea(ph + 1) = areas(a);
                    if opt.MoveNeedsBody
                        [~, cents] = motion(sA, sP, mask, o2, ph, hp, sh);
                    else
                        [~, cents] = motion(sA, sP, mask, o2, ph);
                    end
                    [tp, fp, fn] = matchPoints(cents, T, opt.MatchRadius);
                    col = (c - 1) * nA + a;
                    TP(j, col) = tp; FP(j, col) = fp; FN(j, col) = fn;
                end
            end
        end
        f1 = @(rows) 2 * sum(TP(rows, :), 1) ./ max(2 * sum(TP(rows, :), 1) + ...
                     sum(FP(rows, :), 1) + sum(FN(rows, :), 1), 1);
        [fb, best] = max(f1(1:n));
        if fb == 0
            fprintf(['  %-5s: no threshold matches your corrections at all - movement ', ...
                     'threshold left unchanged (check the clicks)\n'], names{ph + 1});
            continue
        end
        tp = 0; fp = 0; fn = 0;
        for j = 1:n
            others = setdiff(1:n, j);
            [~, cj] = max(f1(others));
            tp = tp + TP(j, cj); fp = fp + FP(j, cj); fn = fn + FN(j, cj);
        end
        cBest = cands(ceil(best / nA)); aBest = areas(mod(best - 1, nA) + 1);
        r.phase = ['moving-' names{ph + 1}]; r.nFrames = n; r.contrast = cBest;
        r.hitRate = tp / max(tp + fn, 1); r.falsePerFrame = fp / n;
        r.precision = tp / max(tp + fp, 1); r.posError = NaN;
        r.clicked = (tp + fn) / n; r.found = (tp + fp) / n;
        r.animalContrast = NaN; r.clicksOutside = NaN;
        cal(end + 1) = r; %#ok<AGROW>
        opt.MinContrast(ph + 1) = cBest; opt.MinArea(ph + 1) = aBest;
        fprintf(['  %-5s: %d frames, threshold %.2f, min. spot %d px -> %.0f%% of crosses are ', ...
                 'moving animals, %.0f%% of moving animals found (cross-validated)\n'], ...
                names{ph + 1}, n, cBest, aBest, 100 * r.precision, 100 * r.hitRate);
    end
end


% =========================================================================
% drift analysis
% =========================================================================
function [opt, swimCal] = swimSetup(mask, opt)
% swimming threshold per phase from the movement check (if available)
    swimCal = [];
    checkFile = fullfile(opt.OutFolder, 'motion_check.mat');
    if numel(opt.SwimPx) == 1, opt.SwimPx = [1 1] * opt.SwimPx; end
    if exist(checkFile, 'file') && opt.CalibrateSwim
        [opt, swimCal] = calibrateSwim(checkFile, mask, opt);
    end
end


function D = driftAnalysis(vids, nF, fps, mask, rr, opt)
    [opt, swimCal] = swimSetup(mask, opt);
    fprintf('Drift analysis: one sample every %g s (swimming: > %g px in 1 s dark, > %g px light)\n', ...
            opt.Drift, opt.SwimPx(1), opt.SwimPx(2));
    stat = rr > 1.05 & rr < 1.6;          % static region for jar / camera movement
    S = emptySample();
    tOff = [0; cumsum(nF(1:end - 1) ./ fps(1:end - 1))];
    t0 = tic;
    for k = 1:numel(vids)
        idx = 1:round(opt.Drift * fps(k)):nF(k) - round(3 * fps(k));
        for i = idx
            e = driftSample(vids{k}, i, fps(k), tOff(k) + (i - 1) / fps(k), mask, opt, stat);
            if ~isempty(e), S(end + 1) = e; end %#ok<AGROW>
        end
        fprintf('  [%d/%d] %s: %d samples so far (%.0f s)\n', k, numel(vids), shortName(vids{k}), ...
                numel(S), toc(t0));
    end
    D.samples = S;
    D.options = opt;
    D.swimCalibration = swimCal;
    D.roi = opt.ROI;
    D.summary = driftSummary(S, opt);
    save(fullfile(opt.OutFolder, 'drift.mat'), 'D');
    writeDriftCsv(S, fullfile(opt.OutFolder, 'drift_samples.csv'));
    if opt.Plot, plotDrift(D, opt); end
end


function S = emptySample()
    S = struct('t', {}, 'phase', {}, 'camShift', {}, 'n', {}, 'nStill', {}, 'nDrift', {}, ...
               'nSwim', {}, 'nInPlace', {}, 'nLost', {}, 'polar', {}, 'polarNull', {}, 'rotation', {}, ...
               'vectors', {});
end


function e = driftSample(video, i, fpsk, tAbs, mask, opt, stat)
% One drift sample at frame i: every detected animal is followed over 3 s in
% six 0.5-s steps (every real frame at 2 fps) and classed:
%   swimming  > SwimPx in the first 1 s (and really going somewhere: at
%             least SwimPx/2 net over 3 s)
%   in place  not swimming, path over 3 s (sum of the 0.5-s steps) > InPlacePx,
%             but net displacement < half the path: back-and-forth / rocking
%   still     none of these, net displacement in 3 s < StillPx
%   drifting  the rest: slow, steady displacement
% Empty if a light switch falls inside the 3 s.
    e = [];
    hs = max(1, round(fpsk / 2));                   % frames per 0.5-s step
    nStep = 6;
    G = cell(1, nStep + 1); meds = zeros(1, nStep + 1);
    for j = 0:nStep
        f = double(toGray(readOne(video, i + j * hs)));
        meds(j + 1) = median(f(mask)); G{j + 1} = f;
    end
    ph = double(meds >= opt.PhaseThreshold);
    if numel(unique(ph)) > 1, return; end
    ph = ph(1);
    Hm = cell(1, nStep + 1); sm = cell(1, nStep + 1);
    for j = 1:nStep + 1
        g = G{j} / max(meds(j), 1);
        sm{j} = gauss(g, opt.Sigma);
        if j == 1, [Hm{j}, shA] = bodyMap(sm{j}, g, mask, opt, ph);
        else, Hm{j} = bodyMap(sm{j}, g, mask, opt, ph); end
    end
    cam = imageShift(gradMag(sm{1}) .* stat, gradMag(sm{end}) .* stat);   % jar / camera shift over 3 s
    P = detectBodies(Hm{1}, shA, mask, phaseContrast(opt, ph), opt);
    md = 0.5 * phaseContrast(opt, ph);
    V = nan(size(P, 1), 5);                         % d1x d1y d3x d3y path3
    for q = 1:size(P, 1)
        pos = P(q, :); st = nan(nStep, 2);
        for j = 1:nStep
            d = followPatch(Hm{j}, Hm{j + 1}, pos, opt.DriftSearch(1), md, opt.BodyScale);
            if any(~isfinite(d)), break; end
            st(j, :) = d - cam / nStep; pos = pos + d;
        end
        V(q, 1:2) = sum(st(1:2, :), 1);                       % NaN if lost within 1 s
        V(q, 3:4) = sum(st, 1);                                % NaN if lost within 3 s
        V(q, 5) = sum(hypot(st(:, 1), st(:, 2)));              % path length
    end
    ok = all(isfinite(V(:, 1:2)), 2);
    nLost = sum(~ok);
    V = V(ok, :); Pq = P(ok, :);
    v = [Pq, V(:, 1:4), zeros(size(V, 1), 1), V(:, 5)];       % x y d1 d3 class path3
    [cls, m3] = classifyMoves(v, opt.SwimPx(ph + 1), opt.StillPx, opt.InPlacePx(min(end, ph + 1)));
    v(:, 7) = cls;
    swim = cls == 2; drift = cls == 1; still = cls == 0; inPlace = cls == 3;
    e = emptySample();
    e(1).t = tAbs; e.phase = ph; e.camShift = hypot(cam(1), cam(2));
    e.n = size(v, 1); e.nStill = sum(still); e.nDrift = sum(drift); e.nSwim = sum(swim);
    e.nInPlace = sum(inPlace);
    e.nLost = nLost;
    e.polar = NaN; e.polarNull = NaN; e.rotation = NaN;
    dv = drift & isfinite(V(:, 3));                  % coordination among drifting animals
    if sum(dv) >= 3
        u = V(dv, 3:4) ./ m3(dv);
        e.polar = hypot(mean(u(:, 1)), mean(u(:, 2)));
        e.polarNull = polarNull(sum(dv));
        rx = Pq(dv, 1) - opt.ROI(1); ry = Pq(dv, 2) - opt.ROI(2); rn = hypot(rx, ry);
        e.rotation = mean(sum(u .* [-ry ./ rn, rx ./ rn], 2));
    end
    e.vectors = v;
end


function out = classExamples(vids, nF, fps, mask, rr, opt)
% Example strips of every movement class (see 'ClassExamples').
    [opt, ~] = swimSetup(mask, opt);
    stat = rr > 1.05 & rr < 1.6;
    n = opt.ClassExamples;
    cnames = {'still', 'drifting', 'swimming', 'inPlace'};
    pnames = {'dark', 'light'};
    tOff = [0; cumsum(nF(1:end - 1) ./ fps(1:end - 1))];
    setSeedGA(opt.EventSeed);
    X = struct('video', {}, 'frame', {}, 'fps', {}, 't', {}, 'phase', {}, 'cls', {}, 'v', {});
    have = zeros(2, 4);
    fprintf('Collecting %d examples per class and phase (still / drifting / swimming / in place)...\n', n);
    t0 = tic;
    for attempt = 1:40 * n
        if all(have(:) >= n), break; end
        seen = any(have > 0, 2);                    % a phase may not occur at all
        if attempt > 10 * n && all(all(have(seen, :) >= n)), break; end
        k = randi(numel(vids));
        i = randi(max(1, nF(k) - round(4 * fps(k))));
        e = driftSample(vids{k}, i, fps(k), tOff(k) + (i - 1) / fps(k), mask, opt, stat);
        if isempty(e) || isempty(e.vectors), continue; end
        for q = randperm(size(e.vectors, 1))
            c = e.vectors(q, 7) + 1;
            if have(e.phase + 1, c) >= n, continue; end
            have(e.phase + 1, c) = have(e.phase + 1, c) + 1;
            X(end + 1) = struct('video', vids{k}, 'frame', i, 'fps', fps(k), 't', e.t, ...
                                'phase', e.phase, 'cls', c - 1, 'v', e.vectors(q, :)); %#ok<AGROW>
            break                                   % one animal per moment (independent examples)
        end
        if mod(attempt, 20) == 0
            fprintf('  %d moments, %.0f s: dark %s, light %s (still drift swim inPlace)\n', attempt, ...
                    toc(t0), mat2str(have(1, :)), mat2str(have(2, :)));
        end
    end
    half = round(30 * opt.BodyScale);
    for ph = [0 1]
        for c = 0:3
            sel = find([X.phase] == ph & [X.cls] == c);
            if isempty(sel), continue; end
            rows = cell(numel(sel), 1);
            for r = 1:numel(sel)
                x = X(sel(r)); hs = max(1, round(x.fps / 2));
                p0 = x.v(1:2);
                tiles = cell(1, 7);
                zm = 1 + 2 * (c == 2);                  % swimmers: 3x wider view (they leave a small crop)
                for j = 0:6
                    f = double(toGray(readOne(x.video, x.frame + j * hs)));
                    f = f / max(prctile_(f(mask), 99), 1);
                    C = cropAt(f, p0, half * zm);
                    if zm > 1, C = C(1:zm:end, 1:zm:end); C = C(1:2 * half + 1, 1:2 * half + 1); end
                    tiles{j + 1} = C;
                end
                T = cat(2, tiles{:});
                T = repmat(min(max(T, 0), 1), [1 1 3]);
                W = 2 * half + 1;
                for j = 0:6                         % start position (red) in every tile
                    T = dot_(T, half + 1, j * W + half + 1, [1 0 0]);
                end
                % followed position after 1 s and 3 s (green)
                if all(isfinite(x.v(3:4))), T = dot_(T, half + 1 + round(x.v(4) / zm), 2 * W + half + 1 + round(x.v(3) / zm), [0 1 0]); end
                if all(isfinite(x.v(5:6))), T = dot_(T, half + 1 + round(x.v(6) / zm), 6 * W + half + 1 + round(x.v(5) / zm), [0 1 0]); end
                T(:, W * (1:6), :) = 1;            % separators
                T(end, :, :) = 1;
                rows{r} = T;
            end
            img = cat(1, rows{:});
            f = fullfile(opt.OutFolder, sprintf('examples_%s_%s.png', pnames{ph + 1}, cnames{c + 1}));
            imwrite(img, f);
        end
    end
    fid = fopen(fullfile(opt.OutFolder, 'class_examples.csv'), 'w');
    fprintf(fid, 'phase,class,row,video,frame,t_s,x,y,net1s_px,net3s_px,path3s_px\n');
    fprintf('\n  %-5s %-9s %4s %10s %10s %11s %10s\n', 'phase', 'class', 'row', 'net 1 s', 'net 3 s', ...
            'path 3 s', 'time (h)');
    for ph = [0 1]
        for c = 0:3
            sel = find([X.phase] == ph & [X.cls] == c);
            for r = 1:numel(sel)
                x = X(sel(r));
                m1 = hypot(x.v(3), x.v(4)); m3 = hypot(x.v(5), x.v(6));
                fprintf(fid, '%s,%s,%d,%s,%d,%.1f,%.1f,%.1f,%.2f,%.2f,%.2f\n', pnames{ph + 1}, ...
                        cnames{c + 1}, r, shortName(x.video), x.frame, x.t, x.v(1), x.v(2), m1, m3, x.v(8));
                fprintf('  %-5s %-9s %4d %8.1f px %8.1f px %9.1f px %10.2f\n', pnames{ph + 1}, ...
                        cnames{c + 1}, r, m1, m3, x.v(8), x.t / 3600);
            end
        end
    end
    fclose(fid);
    fprintf(['\nSaved examples_<phase>_<class>.png in %s: one row per animal, 0 ... 3 s in 0.5-s steps;\n', ...
             'red = start position, green = where it was followed to after 1 s and 3 s.\n', ...
             'The view stays at the start position (swimming: 3x wider view), so a swimmer leaves it.\n'], opt.OutFolder);
    out = X;
end


function C = cropAt(f, p, half)
    [H, W] = size(f);
    C = zeros(2 * half + 1);
    x = round(p(1)); y = round(p(2));
    ys = y - half:y + half; xs = x - half:x + half;
    oy = ys >= 1 & ys <= H; ox = xs >= 1 & xs <= W;
    C(oy, ox) = f(ys(oy), xs(ox));
end


function T = dot_(T, y, x, col)
    for dy = -1:1
        for dx = -1:1
            yy = y + dy; xx = x + dx;
            if yy >= 1 && yy <= size(T, 1) && xx >= 1 && xx <= size(T, 2)
                T(yy, xx, :) = reshape(col, 1, 1, 3);
            end
        end
    end
end


function [cls, m3, m1] = classifyMoves(v, swimPx, stillPx, inPlacePx)
% Classes from [x y d1x d1y d3x d3y class path3]: 0 still, 1 drifting,
% 2 swimming, 3 in place (back and forth). Without the path column (old
% results) only the first three classes are used, as before.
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


% =========================================================================
% event-locked sampling (playbacks + control times)
% =========================================================================
function out = eventAnalysis(vids, nF, fps, mask, rr, opt)
    [opt, swimCal] = swimSetup(mask, opt);
    if isempty(opt.StartTime)
        error('groupActivity:start', 'StartTime (clock time of the first frame) is needed with Events.');
    end
    stat = rr > 1.05 & rr < 1.6;
    tOff = [0; cumsum(nF(1:end - 1) ./ fps(1:end - 1))];
    tEnd = tOff(end) + nF(end) / fps(end);
    logs = opt.PlaybackLog; if ischar(logs), logs = {logs}; end
    tS = [];
    for q = 1:numel(logs), tS = [tS; readLogSeconds(logs{q}, opt.StartTime)]; end %#ok<AGROW>
    tS = sort(tS);
    win = opt.EventWin;
    okS = tS >= win(1) & tS <= tEnd - win(2) - 4;
    fprintf('Events: %d sounds in the log, %d with a full window inside the recording\n', ...
            numel(tS), sum(okS));
    tS = tS(okS);
    phS = zeros(size(tS));
    for e = 1:numel(tS), phS(e) = framePhase(vids, nF, fps, tOff, tS(e), mask, opt); end
    setSeedGA(opt.EventSeed);
    tC = []; phC = []; mC = [];
    for e = 1:numel(tS)
        for c = 1:opt.NControls
            for attempt = 1:500
                tc = win(1) + rand * (tEnd - sum(win) - 4);
                if min(abs([tS; tC] - tc)) < opt.MinDistanceMin * 60, continue; end
                if framePhase(vids, nF, fps, tOff, tc, mask, opt) ~= phS(e), continue; end
                tC(end + 1, 1) = tc; phC(end + 1, 1) = phS(e); mC(end + 1, 1) = e; %#ok<AGROW>
                break
            end
        end
    end
    times = [tS; tC];
    types = [repmat({'sound'}, numel(tS), 1); repmat({'control'}, numel(tC), 1)];
    phs = [phS(:); phC(:)]; matched = [(1:numel(tS))'; mC];
    rel = -win(1):opt.EventStep:win(2);
    fprintf(['  %d sounds + %d controls, sampled every %g s from -%g to +%g s ', ...
             '(swimming: > %g / %g px in 1 s dark / light)\n'], numel(tS), numel(tC), ...
            opt.EventStep, win(1), win(2), opt.SwimPx(1), opt.SwimPx(2));
    Ev = struct('type', types, 'time', num2cell(times), 'phase', num2cell(phs), ...
                'matched', num2cell(matched), 'rel', [], 'samples', []);
    t0 = tic;
    for e = 1:numel(Ev)
        Sx = emptySample(); rr_ = [];
        for r = rel
            tt = Ev(e).time + r;
            k = find(tOff <= tt, 1, 'last');
            i = round((tt - tOff(k)) * fps(k)) + 1;
            if i < 1 || i + 3 * round(fps(k)) > nF(k), continue; end    % crosses a video boundary
            x = driftSample(vids{k}, i, fps(k), tt, mask, opt, stat);
            if isempty(x), continue; end
            Sx(end + 1) = x; rr_(end + 1) = r; %#ok<AGROW>
        end
        Ev(e).rel = rr_; Ev(e).samples = Sx;
        if mod(e, 10) == 0 || e == numel(Ev)
            fprintf('  %d / %d events (%.0f s)\n', e, numel(Ev), toc(t0));
        end
    end
    out.events = Ev;
    out.recording = opt.OutFolder;
    out.videos = vids;
    out.startTime = opt.StartTime;
    out.options = opt;
    out.swimCalibration = swimCal;
    out.roi = opt.ROI;
    f = fullfile(opt.OutFolder, 'events.mat');
    save(f, '-struct', 'out');
    fprintf('Saved %s  ->  pool recordings with playbackAnalysis({file1, file2, ...})\n', f);
end


function ph = framePhase(vids, nF, fps, tOff, tt, mask, opt)
    k = find(tOff <= tt, 1, 'last');
    i = min(max(round((tt - tOff(k)) * fps(k)) + 1, 1), nF(k));
    f = double(toGray(readOne(vids{k}, i)));
    ph = double(median(f(mask)) >= opt.PhaseThreshold);
end


function tE = readLogSeconds(file, startTime)
% Seconds since startTime of each "Sound at time hh:mm:ss.fff" (dates from
% startTime, next day when the clock wraps).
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


function d = followPatch(h0, h1, p, radius, minDark, sc)
% Displacement (px) of the patch around p from map h0 to map h1, found by
% normalised cross-correlation within +/- radius. NaN if no clear match:
%   - correlation < 0.6 (animal turned / hidden)
%   - best match at the edge of the search area (the animal left it or the
%     match latched onto something else)
%   - ambiguous: a second, separate location matches almost as well
%   - no dark body at the new location (h1 not below -minDark there)
    if nargin < 5, minDark = 0; end
    if nargin < 6, sc = 1; end
    if any(~isfinite(p)), d = [NaN NaN]; return; end       % previous step failed
    r = round(12 * sc);                                     % patch half-size
    x = round(p(1)); y = round(p(2));
    [H, W] = size(h0);
    if x - r < 1 || y - r < 1 || x + r > W || y + r > H
        d = [NaN NaN]; return                               % patch itself leaves the image
    end
    if x - r - radius < 1 || y - r - radius < 1 || x + r + radius > W || y + r + radius > H
        % near the image edge: pad with background (0 = no contrast) so the
        % search area still fits; a match in the padding has no dark body
        pd = r + radius;
        h0 = padZero(h0, pd); h1 = padZero(h1, pd);
        x = x + pd; y = y + pd; [H, W] = size(h0);
    end
    T = h0(y - r:y + r, x - r:x + r);
    if std(T(:)) < 1e-6, d = [NaN NaN]; return; end
    Sw = h1(y - r - radius:y + r + radius, x - r - radius:x + r + radius);
    C = normxcorr2(T, Sw);
    C = C(2 * r + 1:end - 2 * r, 2 * r + 1:end - 2 * r);   % valid positions only
    [cmax, ix] = max(C(:));
    if cmax < 0.6, d = [NaN NaN]; return; end              % animal turned / hidden
    [iy, jx] = ind2sub(size(C), ix);
    nb = 2;                                                 % edge margin of the search area
    % prefer nearby matches: a distant location must be clearly better
    [jj, ii] = meshgrid(1:size(C, 2), 1:size(C, 1));
    dist = hypot(jj - (radius + 1), ii - (radius + 1));
    Sc = C - 0.15 * dist / radius;
    [smax, ix] = max(Sc(:));
    [iy, jx] = ind2sub(size(C), ix);
    if C(iy, jx) < 0.6 || iy <= nb || jx <= nb || iy > size(C, 1) - nb || jx > size(C, 2) - nb
        d = [NaN NaN]; return
    end
    ex = round(6 * sc);
    S2 = Sc; S2(max(1, iy - ex):min(end, iy + ex), max(1, jx - ex):min(end, jx + ex)) = -Inf;
    if max(S2(:)) > smax - 0.03, d = [NaN NaN]; return; end  % ambiguous
    if minDark > 0                                          % a dark body at the new place?
        yn = y + iy - (radius + 1); xn = x + jx - (radius + 1);
        w3 = round(3 * sc);
        win = h1(max(1, yn - w3):min(H, yn + w3), max(1, xn - w3):min(W, xn + w3));
        if min(win(:)) > -minDark, d = [NaN NaN]; return; end
    end
    % sub-pixel refinement (parabola)
    dx = jx; dy = iy;
    if jx > 1 && jx < size(C, 2)
        a = C(iy, jx - 1); b = C(iy, jx); c = C(iy, jx + 1); den = a - 2 * b + c;
        if den < 0, dx = jx + 0.5 * (a - c) / den; end
    end
    if iy > 1 && iy < size(C, 1)
        a = C(iy - 1, jx); b = C(iy, jx); c = C(iy + 1, jx); den = a - 2 * b + c;
        if den < 0, dy = iy + 0.5 * (a - c) / den; end
    end
    d = [dx - (radius + 1), dy - (radius + 1)];
end


function B = padZero(A, pd)
    B = zeros(size(A) + 2 * pd, class(A));
    B(pd + 1:end - pd, pd + 1:end - pd) = A;
end


function g = gradMag(I)
    [gx, gy] = gradient(I);
    g = hypot(gx, gy);
end


function s = imageShift(a, b)
% Shift [dx dy] of image b relative to a (phase correlation, sub-pixel).
    a = a - mean(a(:)); b = b - mean(b(:));
    F = fft2(a) .* conj(fft2(b));
    r = real(ifft2(F ./ max(abs(F), eps)));
    [~, ix] = max(r(:));
    [iy, jx] = ind2sub(size(r), ix);
    [H, W] = size(r);
    sub = @(m, l, c, rr_) 0.5 * (l - rr_) / min(l - 2 * c + rr_, -eps);
    l = r(iy, mod(jx - 2, W) + 1); c = r(iy, jx); rt = r(iy, mod(jx, W) + 1);
    fx = jx + sub(0, l, c, rt);
    l = r(mod(iy - 2, H) + 1, jx); rt = r(mod(iy, H) + 1, jx);
    fy = iy + sub(0, l, c, rt);
    dx = fx - 1; dy = fy - 1;
    if dx > W / 2, dx = dx - W; end
    if dy > H / 2, dy = dy - H; end
    s = -[dx, dy];          % movement of b relative to a
end


function p = polarNull(n)
% Expected polarisation of n random directions (Monte Carlo, cached).
    persistent cache
    if isempty(cache), cache = containers.Map('KeyType', 'double', 'ValueType', 'double'); end
    if isKey(cache, n), p = cache(n); return; end
    th = 2 * pi * rand(5000, n);
    p = mean(hypot(mean(cos(th), 2), mean(sin(th), 2)));
    cache(n) = p;
end


function M = driftSummary(S, opt)
    names = {'dark', 'light'};
    fprintf(['\nDRIFT (still: < %g px in 3 s; in place: path > %s px in 3 s, little net; ', ...
             'swimming: > %g / %g px in 1 s (dark/light); drifting: the rest)\n'], ...
            opt.StillPx, mat2str(opt.InPlacePx), opt.SwimPx(1), opt.SwimPx(2));
    fprintf('  %-5s %8s %8s %8s %9s %8s %8s %14s %10s %10s\n', 'Phase', 'samples', 'animals', ...
            'still%', 'inPlace%', 'drift%', 'swim%', 'polar (chance)', 'rotation', 'jar shift');
    M = struct();
    for ph = [0 1]
        s = S([S.phase] == ph);
        if isempty(s), continue; end
        n = sum([s.n]);
        pol = [s.polar]; pn = [s.polarNull]; rot = [s.rotation]; okp = isfinite(pol);
        r.samples = numel(s); r.animals = n;
        r.fracStill = sum([s.nStill]) / max(n, 1);
        r.fracDrift = sum([s.nDrift]) / max(n, 1);
        r.fracSwim = sum([s.nSwim]) / max(n, 1);
        r.fracInPlace = sum([s.nInPlace]) / max(n, 1);
        r.polar = mean(pol(okp)); r.polarNull = mean(pn(okp));
        r.fracPolarAboveChance = mean(pol(okp) > 1.5 * pn(okp));
        r.rotation = mean(rot(isfinite(rot)));
        r.fracLost = sum([s.nLost]) / max(n + sum([s.nLost]), 1);
        r.camShiftMedian = median([s.camShift]);
        r.camShiftP95 = prctile_([s.camShift], 95);
        M.(names{ph + 1}) = r;
        fprintf('  %-5s %8d %8d %7.0f%% %8.0f%% %7.0f%% %7.0f%% %8.2f (%.2f) %10.2f %7.1f px\n', ...
                names{ph + 1}, r.samples, n, 100 * r.fracStill, 100 * r.fracInPlace, 100 * r.fracDrift, ...
                100 * r.fracSwim, r.polar, r.polarNull, r.rotation, r.camShiftMedian);
    end
    for ph = [0 1]
        if isfield(M, names{ph + 1})
            fprintf('  %-5s: %.0f%% of detected animals could not be followed (fast swimming, hidden or turned)\n', ...
                    names{ph + 1}, 100 * M.(names{ph + 1}).fracLost);
        end
    end
    fprintf(['  polar: 1 = all drifting animals move in parallel; compare with chance in brackets.\n', ...
             '  rotation: +1/-1 = all circle the jar (counter-/clockwise), 0 = no common circling.\n', ...
             '  jar shift: median movement of the dish rim within 3 s (> ~1 px = jar/camera moved).\n']);
end


function writeDriftCsv(S, file)
    fid = fopen(file, 'w');
    fprintf(fid, 't_h,phase,jarShift_px,nAnimals,nStill,nInPlace,nDrift,nSwim,nLost,polar,polarChance,rotation\n');
    for i = 1:numel(S)
        e = S(i);
        fprintf(fid, '%.4f,%d,%.4f,%d,%d,%d,%d,%d,%d,%.3f,%.3f,%.3f\n', e.t / 3600, e.phase, e.camShift, ...
                e.n, e.nStill, e.nInPlace, e.nDrift, e.nSwim, e.nLost, e.polar, e.polarNull, e.rotation);
    end
    fclose(fid);
end


function plotDrift(D, opt)
    S = D.samples;
    figure('Color', 'w', 'Name', 'Drift', 'Position', [80 80 1150 700]);
    cD = [0.25 0.25 0.6]; cL = [0.9 0.6 0.1];
    % speed distributions (3-s displacement)
    subplot(2, 3, 1); hold on
    for ph = [1 0]
        v = cell2mat(arrayfun(@(e) e.vectors, S([S.phase] == ph), 'UniformOutput', false)');
        if isempty(v), continue; end
        m3 = hypot(v(:, 5), v(:, 6));
        e = logspace(-1, 2, 40); h = histc(m3, e); h = h / max(sum(h), 1);
        semilogx(e, h, '-', 'Color', ternary(ph, cL, cD), 'LineWidth', 1.5);
    end
    set(gca, 'XScale', 'log');
    xline(opt.StillPx, 'k:');
    xlabel('Displacement in 3 s (px)'); ylabel('Fraction'); legend({'light', 'dark'}); title('How far animals move');
    % class fractions over time: per-minute (or per-sample if sparser) means
    subplot(2, 3, [2 3]); hold on
    t = [S.t]; bw = max(60, opt.Drift);
    e = floor((t - t(1)) / bw); u = unique(e);
    tb = zeros(size(u)); fs = tb; fd = tb; fst = tb; fl = tb; pb = tb; fip = tb;
    for j = 1:numel(u)
        m = e == u(j); nA = sum([S(m).n]); nAll = nA + sum([S(m).nLost]);
        tb(j) = mean(t(m)) / 3600; pb(j) = round(mean([S(m).phase]));
        fs(j) = sum([S(m).nSwim]) / max(nA, 1); fd(j) = sum([S(m).nDrift]) / max(nA, 1);
        fst(j) = sum([S(m).nStill]) / max(nA, 1); fl(j) = sum([S(m).nLost]) / max(nAll, 1);
        fip(j) = sum([S(m).nInPlace]) / max(nA, 1);
    end
    for j = find(pb == 0)
        patch(tb(j) + [-0.5 0.5 0.5 -0.5] * bw / 3600, [0 0 1 1], [0.9 0.9 0.9], 'EdgeColor', 'none');
    end
    plot(tb, fs, '-', 'Color', [0.8 0.2 0.2]); plot(tb, fd, '-', 'Color', [0.2 0.5 0.8]);
    plot(tb, fst, '-', 'Color', [0.3 0.3 0.3]); plot(tb, fl, ':', 'Color', [0.6 0.6 0.6]);
    plot(tb, fip, '-', 'Color', [0.3 0.65 0.3]);
    ylim([0 1]); xlabel('Time (h)'); ylabel('Fraction of followed animals');
    legend({'swimming', 'drifting', 'still', 'not re-found (of all)', 'in place'}, 'Location', 'northeast');
    title(sprintf('Over time (%g-s means; grey = dark)', bw));
    % polarisation vs chance
    subplot(2, 3, 4); hold on
    pol = [S.polar]; pn = [S.polarNull]; ok = isfinite(pol);
    plot(pn(ok), pol(ok), 'k.'); plot([0 1], [0 1], 'r-');
    xlabel('Chance polarisation'); ylabel('Observed polarisation');
    title('Drift directions: parallel? (above red = more than chance)');
    % rotation
    subplot(2, 3, 5);
    rot = [S.rotation]; rot = rot(isfinite(rot));
    if ~isempty(rot), hist(rot, linspace(-1, 1, 21)); end
    xlabel('Common circling (-1 cw ... +1 ccw)'); ylabel('Samples'); title('Circling the jar (convection)');
    % jar shift
    subplot(2, 3, 6);
    plot([S.t] / 3600, [S.camShift], 'k.'); xlabel('Time (h)'); ylabel('Dish rim shift in 3 s (px)');
    title('Jar / camera movement');
end


function S = keepExisting(S, what)
% Drop entries whose video file no longer exists (e.g. removed clips).
    if isempty(S), return; end
    ok = cellfun(@(v) exist(v, 'file') == 2, {S.video});
    if any(~ok)
        fprintf('  (%d %s frame(s) skipped: video no longer found, e.g. %s)\n', sum(~ok), what, ...
                S(find(~ok, 1)).video);
    end
    S = S(ok);
end


function [opt, cal] = calibrateSwim(file, mask, opt)
% Swimming threshold (px moved in 1 s) per phase from the movement check.
% Truth per checked frame: correct crosses + animals marked as missed
% (bodies that moved within the last second). Prediction: detected bodies
% whose displacement between -1 s and 0 s exceeds the threshold.
% Animals that cannot be re-found 1 s earlier are reported separately
% (counted as swimming in 'lostAsSwim').
    cal = struct('phase', {}, 'nFrames', {}, 'swimPx', {}, 'precision', {}, 'recall', {}, ...
                 'precisionLostAsSwim', {}, 'recallLostAsSwim', {});
    tmp = load(file); C = tmp.C;
    if ~isfield(C, 'dets') || isempty(C), return; end
    C = keepExisting(C, 'movement check');
    cands = unique(round((3:1:25) * opt.BodyScale));
    names = {'dark', 'light'};
    fprintf('Swimming threshold from the movement check (moved within %g s):\n', opt.MoveLag);
    for ph = [0 1]
        Cp = C([C.phase] == ph);
        if numel(Cp) < 2, continue; end
        n = numel(Cp);
        TP = zeros(n, numel(cands)); FP = TP; FN = TP; TPl = TP; FPl = TP; FNl = TP;
        for j = 1:n
            A = double(toGray(readOne(Cp(j).video, Cp(j).frame)));
            P = comparisonFrame(Cp(j).video, Cp(j).frame, A, opt, Cp(j).fps);
            if isempty(P), continue; end
            gA = A / max(median(A(mask)), 1); gP = P / max(median(P(mask)), 1);
            [hA, sh] = bodyMap(gauss(gA, opt.Sigma), gA, mask, opt, ph);
            hP = bodyMap(gauss(gP, opt.Sigma), gP, mask, opt, ph);
            B = detectBodies(hA, sh, mask, phaseContrast(opt, ph), opt);
            d = nan(size(B, 1), 1);
            for q = 1:size(B, 1)
                v = followPatch(hA, hP, B(q, :), opt.DriftSearch(1), 0.5 * phaseContrast(opt, ph), opt.BodyScale);
                d(q) = hypot(v(1), v(2));
            end
            T = [Cp(j).dets(~Cp(j).isFalse, :); Cp(j).missed];
            for c = 1:numel(cands)
                sw = d > cands(c);
                [tp, fp, fn] = matchPoints(B(sw, :), T, opt.MatchRadius);
                TP(j, c) = tp; FP(j, c) = fp; FN(j, c) = fn;
                swl = sw | isnan(d);
                [tp, fp, fn] = matchPoints(B(swl, :), T, opt.MatchRadius);
                TPl(j, c) = tp; FPl(j, c) = fp; FNl(j, c) = fn;
            end
        end
        f1 = @(rows) 2 * sum(TP(rows, :), 1) ./ max(2 * sum(TP(rows, :), 1) + ...
                     sum(FP(rows, :), 1) + sum(FN(rows, :), 1), 1);
        [fb, best] = max(f1(1:n));
        if fb == 0
            fprintf('  %-5s: no threshold matches the check - SwimPx left at %g\n', ...
                    names{ph + 1}, opt.SwimPx(ph + 1));
            continue
        end
        tp = 0; fp = 0; fn = 0; tpl = 0; fpl = 0; fnl = 0;
        for j = 1:n
            [~, cj] = max(f1(setdiff(1:n, j)));
            tp = tp + TP(j, cj); fp = fp + FP(j, cj); fn = fn + FN(j, cj);
            tpl = tpl + TPl(j, cj); fpl = fpl + FPl(j, cj); fnl = fnl + FNl(j, cj);
        end
        r.phase = names{ph + 1}; r.nFrames = n; r.swimPx = cands(best);
        r.precision = tp / max(tp + fp, 1); r.recall = tp / max(tp + fn, 1);
        r.precisionLostAsSwim = tpl / max(tpl + fpl, 1); r.recallLostAsSwim = tpl / max(tpl + fnl, 1);
        cal(end + 1) = r; %#ok<AGROW>
        opt.SwimPx(ph + 1) = cands(best);
        fprintf(['  %-5s: %d frames, swimming = more than %d px in 1 s -> %.0f%% of animals called ', ...
                 'swimming did move, %.0f%% of moving animals found (cross-validated)\n', ...
                 '         (counting animals that could not be re-found as swimming: %.0f%% / %.0f%%)\n'], ...
                r.phase, n, r.swimPx, 100 * r.precision, 100 * r.recall, ...
                100 * r.precisionLostAsSwim, 100 * r.recallLostAsSwim);
    end
end


function opt = applyBodyScale(opt, defaults)
% Scale all size settings the user did not set with BodyScale.
    sc = opt.BodyScale;
    if sc == 1, return; end
    lin = {'BodyBg', 'BodyMerge', 'Merge', 'MatchRadius', 'ROIMargin', 'Sigma', ...
           'StillPx', 'SwimPx', 'DriftSearch', 'InPlacePx', 'ExcludeGrow'};
    sq = {'MinArea', 'BodyMinArea'};
    for k = 1:numel(lin)
        if any(strcmp(defaults, lin{k}))
            v = opt.(lin{k}) * sc;
            if ~strcmp(lin{k}, 'Sigma'), v = round(v); end
            opt.(lin{k}) = v;
        end
    end
    for k = 1:numel(sq)
        if any(strcmp(defaults, sq{k})), opt.(sq{k}) = round(opt.(sq{k}) * sc ^ 2); end
    end
    fprintf(['BodyScale %g: BodyBg %g, BodyMerge %g, Merge %g, MinArea %g, BodyMinArea %g, ', ...
             'MatchRadius %g, StillPx %g, SwimPx %g, InPlacePx %g, DriftSearch %g px\n'], sc, opt.BodyBg, ...
            opt.BodyMerge, opt.Merge, opt.MinArea(1), opt.BodyMinArea, opt.MatchRadius, ...
            opt.StillPx, opt.SwimPx(1), opt.InPlacePx(1), opt.DriftSearch(1));
end


function setSeedGA(sd)
% Reproducible random control times.
    if exist('rng', 'file') || exist('rng', 'builtin')
        rng(sd, 'twister');   % also leaves MATLAB's legacy mode if it was on
    else
        rand('seed', sd); %#ok<RAND>
    end
end
