clear;
clc;
close all;
%Review Meeting 3 1b Multiple Targets
% clear; close all; clc;

% Params
filename = 'CW_2T_test_mico_till.m4a';
c        = 3e8;
fc       = 2.445e9;
lambda   = c / fc;
Tp       = 0.5;

% Audio upload
[y, Fs] = audioread(filename);
y = y(:,1);

% Chunking setup (replaces spectrogram's internal segmentation)
N_chunk  = round(Tp * Fs);
win      = hann(N_chunk);
Nfft     = 4 * N_chunk;
M        = floor(length(y) / N_chunk);   % number of non-overlapping chunks

% ---- Manual FFT computation, chunk by chunk ----
S = zeros(Nfft/2 + 1, M);   % rows = frequency bins, columns = time chunks

for k = 1:M
    idx = (k-1)*N_chunk + (1:N_chunk);
    chunk = y(idx);

    % Row-by-row (per-chunk) MS clutter rejection
    chunk_MS = chunk - mean(chunk);

    % Window
    chunk_win = chunk_MS .* win;

    % Zero-padded FFT, keep one-sided spectrum
    Y = fft(chunk_win, Nfft);
    S(:,k) = Y(1:Nfft/2 + 1);
end

% Frequency and time axes (matching spectrogram()'s convention)
F = (0:Nfft/2)' * (Fs/Nfft);                          % Hz
T = ((0:M-1) * N_chunk + N_chunk/2) / Fs;              % s, chunk-center times

% Row-by-Row normalization
P = 20*log10(abs(S) ./ max(abs(S),[],1) + eps);   % note: max(...,1) = per-column

% frequency axis to velocity
V = lambda * F / 2;

% Plot
figure;
imagesc(V, T, P.');
set(gca,"YDir", "reverse")
ylabel('Time (s)');
xlabel('Velocity (m/s)');
title('Velocity-Time Spectrogram');
colorbar;
xlim([0 10]);
caxis([-20 0]);



% ---- Two strongest scatterers per time slice (multi-target) ----
min_sep = 1;   % m/s -- minimum velocity separation to count as distinct targets

v_track1 = nan(1, M);   % strongest target
v_track2 = nan(1, M);   % second-strongest target

for k = 1:M
    mag = abs(S(:,k));

    % Convert min_sep (m/s) into a bin-count for MinPeakDistance
    bin_spacing = V(2) - V(1);
    min_sep_bins = max(1, round(min_sep / bin_spacing));

    [pks, locs] = findpeaks(mag, 'SortStr', 'descend', ...
                                  'MinPeakDistance', min_sep_bins, ...
                                  'NPeaks', 2);

    if numel(locs) >= 1
        v_track1(k) = V(locs(1));
    end
    if numel(locs) >= 2
        v_track2(k) = V(locs(2));
    end
end

v_track1_MA = movmean(v_track1, 5, 'omitnan');
v_track2_MA = movmean(v_track2, 5, 'omitnan');
% ---- Plot: raw vs. filtered velocity trace ----
figure;
plot(T, v_track1, 'b.-', 'LineWidth', 1.2, 'MarkerSize', 8); hold on;
plot(T, v_track2, 'r.-', 'LineWidth', 1.2, 'MarkerSize', 8);

% Moving averages
plot(T, v_track1_MA, '-', 'Color', [0.4 0.7 1.0], 'LineWidth', 2.5);
plot(T, v_track2_MA, '-', 'Color', [1.0 0.5 0.5], 'LineWidth', 2.5);
xlabel('Time (s)');
ylabel('Velocity (m/s)');
title('Velocity of Two Strongest Scatterers vs Time');
%legend('Target 1 (strongest)', 'Target 2 (second-strongest)');
legend('Target 1 raw', 'Target 2 raw', ...
       'Target 1 moving average', 'Target 2 moving average');
grid on;


data = y;
% Time axis for the complete captured signal
t_data = (0:length(data)-1) / Fs;
%% 1. Captured data plot

figure;

plot(t_data, data);

xlabel('Time (s)');
ylabel('Amplitude');
title('Captured Radar Data');
grid on;

xlim([0 t_data(end)]);
ylim([-1.05 1.05]);
