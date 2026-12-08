function R = jpegStills(src, varargin)
%JPEGSTILLS  Save still images at a lower rate (e.g. 1 per second) from a
%Motion-JPEG video, by copying the JPEG bytes of the chosen frames
%unchanged: no decoding, no re-encoding, no quality loss, and fast.
%Works on files VideoReader cannot open (headerless recordings), as well as
%on the files recoverAvi writes.
%
%   R = jpegStills('G:\Birds\...\video.avi', 'FrameRate', 20)
%   R = jpegStills(src, 'FrameRate', 20, 'StillFps', 1, 'OutDir', 'H:\stills')
%
%   Stills are the first frame of every 1/StillFps-s interval, named by
%   seconds from the start of the video: <name>_000000.jpg = 0 s,
%   <name>_000001.jpg = 1 s, ... (with StillFps > 1: <name>_00000.5.jpg ...).
%   A chosen frame that is cut off (no JPEG end marker, e.g. the last frame
%   of a crashed recording) or does not decode is NOT replaced by a
%   neighbour: no file is written for that second, and it is listed in the
%   log. Times come from the frame count, so 'FrameRate' must be the real
%   recording rate (check: number of frames / recording length in s).
%
%   Options
%     'FrameRate'  frames per second of the recording (default 2)
%     'StillFps'   stills per second (default 1)
%     'OutDir'     folder (default <folder of src>\<name>_<StillFps>fps)
%     'Name'       file-name stem (default: name of src without
%                  '_recovered'/'_fixed')
%     'Check'      decode every Nth still with imread to confirm it is a valid
%                  image (default 100; 1 = all, slower; 0 = none)
%
%   Output R: .dir, .stills (written), .missing (seconds with no still),
%   .frames (JPEG frames in the file); log <name>_stills_log.xlsx in OutDir.
%   Frame positions are found by jpegFrames (one pass through the file; kept
%   for the MATLAB session, so running recoverAvi on the same file in the
%   same session first saves this pass).

    p = inputParser;
    p.addParameter('FrameRate', 2);
    p.addParameter('StillFps', 1);
    p.addParameter('OutDir', '');
    p.addParameter('Name', '');
    p.addParameter('Check', 100);
    p.parse(varargin{:});
    opt = p.Results;

    [srcDir, name] = fileparts(src);
    if isempty(opt.Name), name = regexprep(name, '_(recovered|fixed)$', ''); else, name = opt.Name; end
    outDir = opt.OutDir;
    if isempty(outDir), outDir = fullfile(srcDir, sprintf('%s_%gfps', name, opt.StillFps)); end
    if ~exist(outDir, 'dir'), mkdir(outDir); end

    t0 = tic;
    fprintf('%s: finding the JPEG frames (one pass through the file)...\n', name);
    pos = jpegFrames(src, 'positions'); n = numel(pos);
    fprintf('  %d frames = %.2f h at %g frames/s (%.0f s)\n', n, n / opt.FrameRate / 3600, opt.FrameRate, toc(t0));
    if n == 0, error('jpegStills:nojpeg', 'No JPEG frames in %s', src); end

    step = opt.FrameRate / opt.StillFps;                 % frames per still
    k = (0:floor((n - 1) / step))';                      % still number
    idx = 1 + floor(k * step + 1e-9);                    % first frame of each interval
    sec = k / opt.StillFps;
    cap = max(1e6, 4 * median(diff(pos(1:min(end, 1001)))));
    if ~isfinite(cap), cap = 20e6; end

    fi = fopen(src, 'r');
    cleanup = onCleanup(@() fclose(fi));
    ok = false(numel(k), 1); why = strings(numel(k), 1); nextPct = 10;
    for q = 1:numel(k)
        i = idx(q);
        if i < n, len = min(pos(i + 1) - pos(i), cap); else, len = cap; end
        fseek(fi, pos(i), 'bof');
        b = fread(fi, len, '*uint8')';
        e = strfind(char(b), char([255 217]));
        if isempty(e), why(q) = "cut off (no end marker)"; continue; end
        b = b(1:e(end) + 1);
        if opt.StillFps <= 1, fn = sprintf('%s_%06d.jpg', name, round(sec(q)));
        else, fn = sprintf('%s_%07.1f.jpg', name, sec(q)); end
        fn = fullfile(outDir, fn);
        fo = fopen(fn, 'w'); fwrite(fo, b, 'uint8'); fclose(fo);
        if opt.Check > 0 && mod(q - 1, opt.Check) == 0
            try, imread(fn); catch, delete(fn); why(q) = "does not decode"; continue; end
        end
        ok(q) = true;
        if 100 * q / numel(k) >= nextPct
            fprintf('  %3d%% (%d of %d stills, %.0f s)\n', floor(100 * q / numel(k)), q, numel(k), toc(t0));
            nextPct = 10 * floor(100 * q / numel(k) / 10) + 10;
        end
    end

    R.dir = outDir; R.stills = nnz(ok); R.missing = sec(~ok); R.frames = n;
    fprintf('%d stills written to %s, %d missing (%.0f min)\n', R.stills, outDir, nnz(~ok), toc(t0) / 60);

    logFile = fullfile(outDir, [name '_stills_log.xlsx']);
    T1 = table(string(src), n, opt.FrameRate, n / opt.FrameRate / 3600, opt.StillFps, R.stills, nnz(~ok), ...
               'VariableNames', {'video', 'frames', 'frameRate', 'hours', 'stillFps', 'stills', 'missing'});
    T2 = table(sec(~ok), idx(~ok), why(~ok), 'VariableNames', {'secondsFromStart', 'frame', 'reason'});
    writetable(T1, logFile, 'Sheet', 'summary');
    writetable(T2, logFile, 'Sheet', 'missing stills');
    fprintf('Log: %s\n', logFile);
end
