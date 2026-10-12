clear;
clc;
close all;

% Process every available signal level and display it in a 2-by-3 layout.
dbLevels = [40, 50, 60, 70, 80, 90];
recordingFolder = '../../../../RM6_recordings_big/NOPA'; %or NOPA

% Radar and preprocessing parameters
c        = 3e8;
fc       = 5.8e9;
lambda   = c / fc;
applyVelocityFilter = true; % set false to bypass the 0-50 m/s filter
maxVelocity = 10;           % maximum retained speed [m/s]
dopplerCutoffHz = 2 * maxVelocity / lambda;

% One shared figure: two rows and three columns.
figure;
t = tiledlayout(2, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
title(t, 'Signed Velocity-Time Spectrograms');

baseMap = turbo(256);
x = linspace(0, 1, 256);
colorPosition = interp1([0 0.75 1], [0 0.25 1], x, 'linear');
customMap = interp1(x, baseMap, colorPosition, 'linear');
colormap(customMap);

for i = 1:numel(dbLevels)
    db = dbLevels(i);
    fileI = fullfile(recordingFolder, sprintf('RM6_task2_%ddb_im.wav', db));
    fileQ = fullfile(recordingFolder, sprintf('RM6_task2_%ddb_re.wav', db));

    % Audio upload: form a complex baseband signal for signed Doppler.
    [I, Fs] = audioread(fileI);
    [Q, FsQ] = audioread(fileQ);
    if Fs ~= FsQ
        error('The I and Q recordings must have the same sample rate.');
    end
    y = I(:,1) + 1j * Q(:,1);

    % Optional low-pass filter: preserves Doppler frequencies for |v| <= maxVelocity.
    if applyVelocityFilter && dopplerCutoffHz < Fs / 2
        velocityFilter = designfilt('lowpassiir', ...
            'FilterOrder', 8, ...
            'HalfPowerFrequency', dopplerCutoffHz, ...
            'SampleRate', Fs);
        y = filtfilt(velocityFilter, y);
    end

    Tp = 0.1;                         % processing chunk length [s]
    N_chunk = round(Tp * Fs);
    win = hann(N_chunk);
    Nfft = 4 * N_chunk;
    M = floor(length(y) / N_chunk);
    S = zeros(Nfft, M);

    for k = 1:M
        sampleIndex = (k-1) * N_chunk + (1:N_chunk);
        chunk = y(sampleIndex) - mean(y(sampleIndex));
        S(:,k) = fftshift(fft(chunk .* win, Nfft));
    end

    F = (-Nfft/2:Nfft/2-1)' * (Fs / Nfft);
    V = lambda * F / 2;
    T = ((0:M-1) * N_chunk + N_chunk/2) / Fs;
    P = 20 * log10(abs(S) ./ max(abs(S), [], 1) + eps);

    ax = nexttile;
    imagesc(ax, V, T, P.');
    set(ax, 'YDir', 'reverse');
    xlabel(ax, 'Velocity (m/s)');
    ylabel(ax, 'Time (s)');
    title(ax, sprintf('%d dB', db));
    xlim(ax, [-10 10]);
    clim(ax, [-20 0]);
end

cb = colorbar;
cb.Layout.Tile = 'east';
cb.Label.String = 'Relative magnitude (dB)';

