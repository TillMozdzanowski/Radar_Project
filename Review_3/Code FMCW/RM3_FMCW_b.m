% Audio upload
[y, Fs] = audioread('../../../FMCW_2Targets_AkshayandMicor.m4a');
disp(size(y))
disp(Fs)
data = y(:,1);
sync = y(:,2);

%Params
c        = 3e8;
fc       = 2.45e9;
f_start = 2.4e9;
f_stop  = 2.5e9;
lambda   = c / fc;

threshold = 0;
sync_pulse = sync > threshold; %step 3, create logical function

%data_upchirp = data(sync_pulse); %stept 4, mask, only take upchirps

% Step 4: Split backscatter into up-chirps and place in matrix

start_idx = find(diff([0; sync_pulse]) == 1);
end_idx   = find(diff([sync_pulse; 0]) == -1);

% Determine typical up-chirp length
N = mode(end_idx - start_idx + 1); %take most frequent chirp length

% Number of up-chirps
M = length(start_idx);

% Keep only complete chirps and put each chirp in one column
data_matrix = zeros(M, N);

for k = 1:M
    data_matrix(k,:) = data(start_idx(k):start_idx(k)+N-1);
end
%plot matrix
data_matrix;

%clutter rejection

column_mean = mean(data_matrix, 1); %take mean across each column

data_MS = data_matrix - column_mean;
%data_MS = data_matrix;

%step 6
T = (start_idx - 1) / Fs; %timestamp of each up chirp start

% Step 7: 2-pulse MTI
data_2MTI = data_MS(2:end, :) - data_MS(1:end-1, :);
data_3MTI = data_MS(3:end, :) - 2*data_MS(2:end-1, :) + data_MS(1:end-2, :);
trafo = data_2MTI;

% Hann window
win_hann = hann(N).';
trafo = trafo .* win_hann;


Nfft = 4*N;
% Original data
Y = ifft(trafo, Nfft, 2);

Y_dB = 20*log10(abs(Y) + eps);
Y_half   = Y_dB(:, 1:Nfft/2);

Y_norm = Y_half - max(Y_half(:)); 
Y_norm_row = Y_half - max(Y_half, [], 2);

% Range axis

BW = f_stop-f_start;                 % chirp bandwidth [Hz]

delta_R = c / (2 * BW)     % range resolution [m]


R_max = N * delta_R / 2;      % maximum range [m]

R = linspace(0, R_max, Nfft/2);  % range axis

% Step 12: Final range-time spectrograms

% Time arrays for MTI data
T_2MTI = T(2:end);
T_3MTI = T(3:end);
T_final = T_2MTI;

% Plot
figure;
imagesc(R, T_final, Y_norm);

set(gca,"YDir", "reverse")

ylabel('Time (s)');
xlabel('Range (m)');
title('Range-Time Spectrogram');
colorbar;
xlim([0 50]);
caxis([-60 0]); 

% Plot
figure;
imagesc(R, T_final, Y_norm_row);

set(gca,"YDir", "reverse")

ylabel('Time (s)');
xlabel('Range (m)');
title('Range-Time Spectrogram');
colorbar;
xlim([0 50]);
caxis([-10 0]); 

% Plot
figure;
imagesc(R, T_final, Y_norm_row);

set(gca,"YDir", "reverse")

ylabel('Time (s)');
xlabel('Range (m)');
title('Range-Time Spectrogram');
colorbar;
xlim([0 50]);
caxis([-40 0]); 

%taking the strongest two
% ---- Two strongest scatterers per time slice (multi-target) ----

min_sep = 7.0;       % minimum range separation [m]
NPeaks  = 2;         % number of targets

r_track1 = nan(1, size(Y_norm, 1));   % strongest target
r_track2 = nan(1, size(Y_norm, 1));   % second-strongest target

% Convert minimum range separation into FFT-bin distance
bin_spacing = R(2) - R(1);
min_sep_bins = max(1, round(min_sep / bin_spacing));

for k = 1:size(Y_norm, 1)

    % Range spectrum for this chirp
    mag = 10.^(Y_norm(k,:) / 20);

    % Find the strongest two peaks
    [pks, locs] = findpeaks(mag, ...
                            'SortStr', 'descend', ...
                            'MinPeakDistance', min_sep_bins, ...
                            'NPeaks', NPeaks);

    % Strongest target
    if numel(locs) >= 1
        r_track1(k) = R(locs(1));
    end

    % Second-strongest target
    if numel(locs) >= 2
        r_track2(k) = R(locs(2));
    end
end

% check sanity
r_track1 = checksanity(r_track1);
r_track2 = checksanity(r_track2);

% ---- Moving average ----

MA_window = 8;

r_track1_smooth = movmean(r_track1, MA_window, 'omitnan');
r_track2_smooth = movmean(r_track2, MA_window, 'omitnan');


% ---- Plot two targets ----

figure;

% Raw detected peaks
plot(T_final, r_track1, 'b.-', ...
   'LineWidth', 1.0, 'MarkerSize', 6);
hold on;

plot(T_final, r_track2, 'r.-', ...
   'LineWidth', 1.0, 'MarkerSize', 6);

% Moving averages
plot(T_final, r_track1_smooth, '-', ...
    'Color', [0.4 0.7 1.0], 'LineWidth', 1.5);

plot(T_final, r_track2_smooth, '-', ...
    'Color', [1.0 0.5 0.5], 'LineWidth', 1.5);

xlabel('Time (s)');
ylabel('Range (m)');
title('Range of Two Strongest Scatterers vs Time');

legend('Target 1 raw', ...
       'Target 2 raw', ...
       'Target 1 moving average', ...
       'Target 2 moving average');

grid on;
%xlim([0 35]);


%% Additional plots required for range measurement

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


%% 2. Captured synchronization signal

figure;

plot(t_data, sync);

xlabel('Time (s)');
ylabel('Sync amplitude');
title('Captured Synchronization Signal');
grid on;

xlim([0 t_data(end)]);


%% 2b. Zoomed synchronization signal

% Select a short section to clearly show the sync pulses
zoom_start = 5;       % [s]
zoom_duration = 0.1;  % [s]

figure;

plot(t_data, sync);

xlabel('Time (s)');
ylabel('Sync amplitude');
title('Captured Synchronization Signal - Zoom');
grid on;

xlim([zoom_start zoom_start + zoom_duration]);


%% 3. Parsed up-chirp data overlaid on synchronization signal

% Create a vector containing only the parsed up-chirp data.
% All other samples are set to NaN so that MATLAB does not plot them.

parsed_upchirp = zeros(size(data));

for k = 1:M

    idx = start_idx(k):start_idx(k)+N-1;

    % Make sure the indices are inside the recorded data
    if idx(end) <= length(data)
        parsed_upchirp(idx) = data(idx);
    end

end


figure;

plot(t_data, sync, 'r');
hold on;

plot(t_data, parsed_upchirp, 'b');

xlabel('Time (s)');
ylabel('Amplitude');
title('Parsed Up-Chirp Data Overlaid on Synchronization Signal');

legend('Sync signal', 'Parsed up-chirp data');

grid on;

xlim([0 t_data(end)]);


%% 3b. Zoomed parsed up-chirp data overlaid on sync

figure;

plot(t_data, sync, 'r');
hold on;

plot(t_data, parsed_upchirp, 'b');

xlabel('Time (s)');
ylabel('Amplitude');
title('Parsed Up-Chirp Data Overlaid on Sync - Zoom');

legend('Sync signal', 'Parsed up-chirp data');

grid on;

xlim([zoom_start zoom_start + zoom_duration]);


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
            tolerance = 3;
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
