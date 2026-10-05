clear;
clc;
close all;
%Review Meeting 3 1b Multiple Targets
% clear; close all; clc;

% Params
c        = 3e8;
fc       = 5.8e9;
lambda   = c / fc;
Tp       = 0.5;
applyVelocityFilter = true; % set false to bypass the 0-50 m/s filter
maxVelocity = 50;           % maximum retained speed [m/s]
dopplerCutoffHz = 2 * maxVelocity / lambda;


% Audio upload: use the complex I/Q phasor for signed Doppler.
%[I, Fs] = audioread('../../../../Recordings_RM5/2b_RE.wav');
%[Q, FsQ] = audioread('../../../../Recordings_RM5/2b_IM.wav');

[I, Fs] = audioread('../../../../Recordings_RM5/RM5_Task2akshay_re.wav');
[Q, FsQ] = audioread('../../../../Recordings_RM5/RM5_Task2akshay_im.wav');

if Fs ~= FsQ
    error('The I and Q recordings must have the same sample rate.');
end
I = I(:,1);
Q = Q(:,1);
% Use I + 1j*Q instead if this convention labels a known motion backwards.
y = I - 1j*Q;

% Optional low-pass filter: preserves Doppler frequencies for |v| <= 50 m/s.
if applyVelocityFilter
    if dopplerCutoffHz >= Fs / 2
        warning('Velocity filter disabled: its cutoff must be below the Nyquist frequency.');
    else
        velocityFilter = designfilt('lowpassiir', ...
            'FilterOrder', 8, ...
            'HalfPowerFrequency', dopplerCutoffHz, ...
            'SampleRate', Fs);
        y = filtfilt(velocityFilter, y);
    end
end

% Chunking setup (replaces spectrogram's internal segmentation)
N_chunk  = round(Tp * Fs);
win      = hann(N_chunk);
Nfft     = 4 * N_chunk;
M        = floor(length(y) / N_chunk);   % number of non-overlapping chunks

% ---- Manual FFT computation, chunk by chunk ----
S = zeros(Nfft, M);         % rows = signed-frequency bins, columns = time chunks

for k = 1:M
    idx = (k-1)*N_chunk + (1:N_chunk);
    chunk = y(idx);

    % Row-by-row (per-chunk) MS clutter rejection
    chunk_MS = chunk - mean(chunk);

    % Window
    chunk_win = chunk_MS .* win;

    % Zero-padded, centred FFT to retain positive and negative Doppler
    Y = fftshift(fft(chunk_win, Nfft));
    S(:,k) = Y;
end

% Frequency and time axes (matching spectrogram()'s convention)
F = (-Nfft/2:Nfft/2-1)' * (Fs/Nfft);                  % signed Hz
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
title('Signed Velocity-Time Spectrogram');
colorbar;
xlim([-10 10]);
caxis([-40 0]);



% ---- Two strongest scatterers per time slice (multi-target) ----
min_sep = 1;   % m/s -- minimum velocity separation to count as distinct targets
vMin = 0.1;    % reject stationary leakage close to zero velocity [m/s]
vMax = 50;     % physically plausible maximum target speed [m/s]
valid = abs(V) >= vMin & abs(V) <= vMax;
validIndices = find(valid);

v_track1 = nan(1, M);   % strongest target
v_track2 = nan(1, M);   % second-strongest target

for k = 1:M
    mag = abs(S(valid,k));

    % Convert min_sep (m/s) into a bin-count for MinPeakDistance
    bin_spacing = V(2) - V(1);
    min_sep_bins = max(1, round(min_sep / bin_spacing));

    [pks, locs] = findpeaks(mag, 'SortStr', 'descend', ...
                                  'MinPeakDistance', min_sep_bins, ...
                                  'NPeaks', 2);

    if numel(locs) >= 1
        v_track1(k) = V(validIndices(locs(1)));
    end
    if numel(locs) >= 2
        v_track2(k) = V(validIndices(locs(2)));
    end
end

% check sanity
% v_track1 = checksanity(v_track1); % disabled: real direction changes can be large jumps
% v_track2 = checksanity(v_track2); % disabled: real direction changes can be large jumps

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
title('Signed Velocity of Two Strongest Scatterers vs Time');
%legend('Target 1 (strongest)', 'Target 2 (second-strongest)');
legend('Target 1 raw', 'Target 2 raw', ...
       'Target 1 moving average', 'Target 2 moving average');
grid on;


data = [I, Q];
% Time axis for the complete captured signal
t_data = (0:length(data)-1) / Fs;
%% 1. Captured data plot

figure;

plot(t_data, data);

xlabel('Time (s)');
ylabel('Amplitude');
title('Captured I and Q Radar Data');
grid on;
legend('I', 'Q');

xlim([0 t_data(end)]);
ylim([-1.05 1.05]);

%% functions
%%functios
function idxMax = checksanity(idxMax_raw) %sanity function. check if jump makes sense

    % ---------------------------------------------------------
    % Peak jump rejection / confirmation
    % ---------------------------------------------------------
    
    maxJumpBins = 10;      % maximum allowed jump without confirmation
    windowSize  = 15;       % number of chirps used for confirmation
    minOccur    = 10;       % candidate must appear at least this many times
    
    idxMax = zeros(size(idxMax_raw));
    
    % First value
    idxMax(1) = idxMax_raw(1);
    
    for k = 2:length(idxMax_raw)
    
        currentBin = idxMax_raw(k);
        previousBin = idxMax(k-1);
    
        jump = abs(currentBin - previousBin);
    
        % Small jump -> accept immediately
        if jump <= maxJumpBins
    
            idxMax(k) = currentBin;
    
        else
    
            % Large jump -> investigate whether this is a real new target
    
            % Look at the next window of raw detected peaks
            windowEnd = min(k + windowSize - 1, length(idxMax_raw));
    
            candidateBins = idxMax_raw(k:windowEnd);
    
            % Count values close to the candidate
            tolerance = 1;
            occurrences = sum(abs(candidateBins - currentBin) <= tolerance); %how often are bins close to currentbin (new freq)
    
            if occurrences >= minOccur
                % New frequency occurs often enough -> accept it
                idxMax(k) = currentBin;
            else
                % Probably an isolated noise peak -> keep previous value
                idxMax(k) = previousBin;
            end
    
        end
    
    end
end
