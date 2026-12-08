function pxmm = jarPxPerMm(video, jarMm, frac)
%JARPXPERMM  Scale (px per mm) of a single video from the outer edge of the
%jar: click 4-8 points on the OUTER edge, then Enter. For recordings
%without a sessions sheet (jarMeasure needs one).
%
%   pxmm = jarPxPerMm('G:\...\Videos')            % first video in the folder
%   pxmm = jarPxPerMm('G:\...\video.avi')
%   pxmm = jarPxPerMm(video, 62, 0.8)              % frame at 80% of the video (default 10%)
%   pxmm = jarPxPerMm(video, 124.1)               % jar rim in bottom-plane mm (default 124.1; the rim is
%                                                 % nearer the camera than the animals: NOT the physical 88.3 mm)
    if nargin < 2 || isempty(jarMm), jarMm = 124.1; end
    if nargin < 3 || isempty(frac), frac = 0.1; end      % where in the video (0-1)
    if exist(video, 'dir')
        V = aviDir(video); if isempty(V), error('jarPxPerMm:none', 'No video in %s', video); end
        video = fullfile(V(1).folder, V(1).name);
    end
    img = readFrameSafe(video, max(1, round(frac * videoFrames(video))));
    fh = figure('Color', 'w'); imshow(img, []); hold on
    title('click 4-8 points on the OUTER edge of the jar, then Enter');
    [x, y] = ginput;
    if numel(x) < 3, close(fh); error('jarPxPerMm:points', 'At least 3 points needed.'); end
    A = [x, y, ones(numel(x), 1)]; s = A \ (x .^ 2 + y .^ 2);
    cx = s(1) / 2; cy = s(2) / 2; r = sqrt(s(3) + cx ^ 2 + cy ^ 2);
    th = linspace(0, 2 * pi, 200); plot(cx + r * cos(th), cy + r * sin(th), 'g-', 'LineWidth', 1.5);
    pxmm = 2 * r / jarMm;
    title(sprintf('outer edge: radius %.1f px -> %.2f px/mm (jar %.1f mm)', r, pxmm, jarMm));
    fprintf('Outer jar edge: centre (%.0f, %.0f), radius %.1f px -> %.3f px/mm\n', cx, cy, r, pxmm);
end
