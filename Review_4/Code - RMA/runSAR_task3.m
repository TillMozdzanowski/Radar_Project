clear; clc; close all;

% step 1
filename = '../../../Recording_SAR/SAR_final_measurement.m4a';
[data_raw, Fs] = audioread(filename);

% step 2
radar_backscatter = data_raw(:, 1); % Channel 1: Down-converted radar echo
sync_signal       = data_raw(:, 2); % Channel 2: Square wave synchronization pulse

num_samples = length(radar_backscatter);
t_full = (0:num_samples-1) / Fs;    % Full measurement time vector (seconds)

% step 3
threshold = 0;
sync_binary = double(sync_signal > threshold); % Set values > 0 to 1, else 0

%step 4
% 4a. Set profile duration (Trp) and guard band duration
Trp    = 0.30;              % Profile time per position (250 ms - 500 ms)
Nrp    = round(Trp * Fs);   % Number of samples per position
Tguard = 0.02;              % 20 ms guard band to bypass motor vibration
Nguard = round(Tguard * Fs);

% 4b. Find position starts (long zero gap indicates motor rail movement)
min_stop_gap = round(0.10 * Fs); % 100 ms gap threshold between rail stops
rising_edges = find(diff([0; sync_binary]) == 1);
position_starts = rising_edges([1; find(diff(rising_edges) > min_stop_gap) + 1]);

M_raw = length(position_starts);

% 4c. Extract data into Position Matrices [M_raw x Nrp]
data_pos_raw = zeros(M_raw, Nrp);
sync_pos_raw = zeros(M_raw, Nrp);

for m = 1:M_raw
    start_idx = position_starts(m) + Nguard;
    end_idx   = start_idx + Nrp - 1;
    
    if end_idx <= length(radar_backscatter)
        data_pos_raw(m, :) = radar_backscatter(start_idx:end_idx);
        sync_pos_raw(m, :) = sync_binary(start_idx:end_idx);
    else
        M_raw = m - 1;
        data_pos_raw = data_pos_raw(1:M_raw, :);
        sync_pos_raw = sync_pos_raw(1:M_raw, :);
        break;
    end
end

% 4d. Enforce an ODD number of positions (Discards last if even)
if mod(M_raw, 2) == 0
    M = M_raw - 1; % Truncate to odd
else
    M = M_raw;
end

DataMatrix1 = data_pos_raw(1:M, :); % Parsed radar backscatter matrix
SyncMatrix1 = sync_pos_raw(1:M, :); % Parsed sync pulse matrix
