clear;
clc;
close all;

% Audio upload
[y, Fs] = audioread('../../../Recording_SAR/SAR_final_measurement.m4a');
%[y, Fs] = audioread('../../../Recording_SAR/SAR_NEW_TEST_File.m4a');
disp(size(y));
disp(Fs);
data = y(:,1);
sync = y(:,2);
sync_amplitude_threshold = 0.02; % Separates sync activity from noise

% Use only an initial section while developing and debugging the algorithm.
analysis_duration = inf; % [s]; set to Inf to use the full recording
num_analysis_samples = min(length(data), round(analysis_duration * Fs));
data = data(1:num_analysis_samples);
sync = sync(1:num_analysis_samples);

%% Diagnostic: Inspect the two recorded audio channels
recording_time = (0:length(data)-1) / Fs;
max_plot_samples = 50000;
plot_stride = max(1, ceil(length(data) / max_plot_samples)); %just to not plot whole signal
plot_indices = 1:plot_stride:length(data);

figure('Name', 'Raw sync channel');
plot(recording_time(plot_indices), sync(plot_indices));
%yline(sync_amplitude_threshold, '--r', 'Active threshold'); %to show
%threshhold
%yline(-sync_amplitude_threshold, '--r');
grid on;
ylabel('Sync amplitude');
xlabel('Time (s)');
title('Raw sync channel');
%{
figure('Name', 'Raw radar-backscatter channel');
plot(recording_time(plot_indices), data(plot_indices));
grid on;
xlabel('Time (s)');
ylabel('Radar backscatter amplitude');
title('Raw radar-backscatter channel');
%}
%Params
f_start = 2.4e9;
f_stop  = 2.5e9;

fc = (f_start + f_stop) / 2;    % Centre frequency (Hz)
BW = f_stop - f_start;          % Radar bandwidth (Hz)

c = 299792458;  

lambda   = c / fc;

Tp = 5e-3;

threshold = 0;
sync_pulse = sync > threshold; % Step 3: create logical sync signal

%% Task 3a: Raw radar-data and sync signals (zoomed)
raw_zoom_start = 28;                 % Choose a time containing active chirps [s]
raw_zoom_duration = 50e-3;           % Short enough to see individual chirps [s]
raw_start_sample = max(1, round(raw_zoom_start * Fs) + 1);
raw_end_sample = min(length(data), ...
    raw_start_sample + round(raw_zoom_duration * Fs) - 1);
raw_zoom_indices = raw_start_sample:raw_end_sample;

figure('Name', 'Task 3a: raw data and sync zoom');
subplot(2, 1, 1);
plot(recording_time(raw_zoom_indices), data(raw_zoom_indices));
grid on;
ylabel('Radar backscatter');
title('Raw radar-data channel');
subplot(2, 1, 2);
plot(recording_time(raw_zoom_indices), sync(raw_zoom_indices));
grid on;
xlabel('Time (s)');
ylabel('Sync amplitude');
title('Raw sync channel');

%% Step 3 correction: Separate pause detection from upchirp detection
pause_threshold = 0.02; %threshold because of random sync noise
envelope_window = 50e-3; % [s], suppresses short isolated sync spikes
envelope_samples = max(1, round(envelope_window * Fs));
sync_envelope = movmean(abs(sync), envelope_samples);
is_sync_active = sync_envelope >= pause_threshold; %check if signal pause or not

% Reject short high-amplitude switching transients; keep only sustained
% active blocks that can contain radar measurements.
min_active_block_duration = 1; % [s]
min_active_block_samples = round(min_active_block_duration * Fs);
active_edges = diff([false; is_sync_active; false]);
active_start = find(active_edges == 1); %edges where sync gets active
active_end = find(active_edges == -1) - 1; %edges where sync gets paused
is_long_active_block = ...
    (active_end - active_start + 1) >= min_active_block_samples; %true in indices of long active blocks. so we have all start-end blocks and check length
is_sync_active_clean = false(size(is_sync_active)); %vector of false entries, contains all active blocks
for block_index = find(is_long_active_block).'
    is_sync_active_clean(active_start(block_index):active_end(block_index)) = true;
end
is_sync_active = is_sync_active_clean;
is_pause = ~is_sync_active;

% Diagnostic: verify the envelope-based pause and active-block detection.
%{
figure('Name', 'Sync classification check');
subplot(3, 1, 1);
plot(recording_time(plot_indices), sync(plot_indices));
hold on;
yline(pause_threshold, '--r');
yline(-pause_threshold, '--r');
grid on;
ylabel('Raw sync');
title('Raw sync: red = pause threshold');

subplot(3, 1, 2);
stairs(recording_time(plot_indices), double(is_pause(plot_indices)));
ylim([-0.1, 1.1]);
grid on;
ylabel('is\_pause');

subplot(3, 1, 3);
stairs(recording_time(plot_indices), double(is_sync_active(plot_indices)));
ylim([0, 1.1]);
grid on;
xlabel('Time (s)');
ylabel('is\_sync\_active');
title('Confirmed sync-active blocks');

% Inspect one active block at native resolution before detecting chirp starts.
sync_zoom_start = 28; % [s]
sync_zoom_duration = 1; % [s]
zoom_start_sample = max(1, round(sync_zoom_start * Fs) + 1);
zoom_end_sample = min(length(sync), ...
    round((sync_zoom_start + sync_zoom_duration) * Fs));
zoom_indices = zoom_start_sample:zoom_end_sample;
fine_envelope = movmean(abs(sync(zoom_indices)), max(1, round(1e-3 * Fs)));

figure('Name', 'Native-resolution sync zoom');
subplot(2, 1, 1);
plot(recording_time(zoom_indices), sync(zoom_indices));
grid on;
ylabel('Raw sync');
title('Raw sync inside one confirmed active block');

subplot(2, 1, 2);
plot(recording_time(zoom_indices), fine_envelope);
hold on;
yline(pause_threshold, '--r', 'Pause threshold');
grid on;
xlabel('Time (s)');
ylabel('1 ms envelope');
%}

%% Step 4: Split the recording into rail-position segments
Trp = 1000e-3;                        % Chosen scan/integration time per rail position [s]
num_positions = 11;                  % Number of rail positions (must be odd)
position_spacing = 0.06;             % Measured rail spacing [m]

% An odd position count keeps one radar position at the rail centre.
assert(mod(num_positions, 2) == 1, ...
    'num_positions must be odd.');
rail_length = (num_positions - 1) * position_spacing; % Effective rail length [m]

% A long sync-off interval separates two rail positions.
min_position_gap = 3;               % Minimum quiet pause duration [s]
min_gap_samples = round(min_position_gap * Fs);
sync_off = is_pause;
sync_off_edges = diff([false; sync_off; false]); %append false at start and end of sync_off, diff gives 1 for rising edge -1 for falling edge of sync_off
gap_start = find(sync_off_edges == 1); %falling edge of sync_pulse
gap_end = find(sync_off_edges == -1) - 1; %rising edge of sync_pulse
is_position_gap = (gap_end - gap_start + 1) >= min_gap_samples; %vector element 1 if index gap is bigger than min_gap_samples
gap_start = gap_start(is_position_gap); %they now only contain the long gap indices
gap_end = gap_end(is_position_gap);

% Each position begins after one long gap and ends at the following gap.
position_start = gap_end + 1;
position_end = [gap_start(2:end) - 1; length(data)]; %last position ends just when data ends
num_positions_available = length(position_start);

if num_positions > num_positions_available
    warning(['Requested %d rail positions, but only %d long sync-off ' ...
        'periods were found. Using all available positions.'], ...
        num_positions, num_positions_available);
end

num_positions_found = min(num_positions, num_positions_available);
position_start = position_start(1:num_positions_found);
position_end = position_end(1:num_positions_found);

fprintf(['Requested rail positions: %d | Long sync-off periods found: %d ' ...
    '| Positions used: %d\n'], ...
    num_positions, num_positions_available, num_positions_found);

%% Task 3b: One parsed rail position, radar data and sync together
parsed_position_index = min(1, num_positions_found);
parsed_indices = position_start(parsed_position_index): ...
    position_end(parsed_position_index);
parsed_time = recording_time(parsed_indices) - recording_time(parsed_indices(1));

figure('Name', 'Task 3b: parsed rail position');
subplot(2, 1, 1);
plot(parsed_time, data(parsed_indices));
xlim([0,0.5]);
grid on;
ylabel('Radar backscatter');
title(sprintf('Parsed radar data: rail position %d', parsed_position_index));
subplot(2, 1, 2);
plot(parsed_time, sync(parsed_indices));
xlim([0,0.5]);
grid on;
xlabel('Time within parsed position (s)');
ylabel('Sync amplitude');
title(sprintf('Parsed sync: rail position %d', parsed_position_index));

%% Step 5: Extract, equalise, and integrate upchirps per rail position
% The rising sync edge marks the beginning of one upchirp.
guard_duration = 1; % [s], ignore settling time after a new rail position
guard_samples = round(guard_duration * Fs);
scan_window_samples = round(Trp * Fs); %AMOUNT OF SCAN TIME
upchirp_length_samples = round(Tp * Fs);
min_edge_distance = round(0.75 * Tp * Fs);

% Use hysteresis rather than a zero crossing: noise or a rounded ramp can
% cross zero at a different point from one cycle to the next. A new pulse
% is armed only after the sync falls below -0.3, and starts at +0.3.
sync_low_threshold = -0.3;
sync_high_threshold = 0.3;
upchirp_starts = [];
is_armed = false;
for sample_index = 1:length(sync)
    if sync(sample_index) <= sync_low_threshold
        is_armed = true;
    elseif is_armed && sync(sample_index) >= sync_high_threshold
        upchirp_starts(end+1, 1) = sample_index;
        is_armed = false;
    end
end
upchirp_starts = upchirp_starts(is_sync_active(upchirp_starts));

% Reject any extra threshold crossings caused by short switching spikes.
upchirp_starts = upchirp_starts([true; ...
    diff(upchirp_starts) >= min_edge_distance]); %don't get that

if length(upchirp_starts) > 1
    measured_chirp_period = median(diff(upchirp_starts)) / Fs;
    fprintf('Measured rising-edge repetition period: %.3f ms\n', ...
        measured_chirp_period * 1e3);
end

upchirp_starts_per_position = cell(num_positions_found, 1); %cell can hold anything, these cells will hold all upchirp starts for each position
upchirp_ends_per_position = cell(num_positions_found, 1);
all_upchirp_lengths = []; %starts empty vector
shortened_scan_windows = 0;

for position_index = 1:num_positions_found %loop over all rail positions
    usable_start = position_start(position_index) + guard_samples;
    requested_window_end = usable_start + scan_window_samples - 1;
    usable_end = min(position_end(position_index), requested_window_end); %window end of all positions
    if usable_end < requested_window_end
        shortened_scan_windows = shortened_scan_windows + 1;
    end
    last_valid_start = usable_end - upchirp_length_samples + 1;

    if usable_start <= last_valid_start
        current_starts = upchirp_starts(upchirp_starts >= usable_start & ...
            upchirp_starts <= last_valid_start);
    else
        current_starts = [];
    end
    current_ends = current_starts + upchirp_length_samples - 1;

    upchirp_starts_per_position{position_index} = current_starts;
    upchirp_ends_per_position{position_index} = current_ends;
    all_upchirp_lengths = [all_upchirp_lengths; ...
        current_ends - current_starts + 1];
end

if shortened_scan_windows > 0
    warning(['Trp = %.0f ms exceeds the available post-guard time at %d ' ...
        'position(s). Only the available upchirps were integrated there.'], ...
        Trp * 1e3, shortened_scan_windows);
end
fprintf('Integration window Trp: %.0f ms after the %.0f ms guard band.\n', ...
    Trp * 1e3, guard_duration * 1e3);

assert(~isempty(all_upchirp_lengths), ...
    'No upchirps were found after applying the Trp guard band.');

% The modal length checks the detected pulses; use the known radar value
% N = Fs*Tp for the common upchirp length, as in the lecture method.
N_measured = mode(all_upchirp_lengths); %just to check
N = round(Fs * Tp);
if N_measured ~= N
    warning('Measured modal upchirp length is %d samples; Fs*Tp gives %d.', ...
        N_measured, N);
end
upchirps_per_position = cell(num_positions_found, 1); %Creates a cell array with one cell per rail position. Each cell will contain all individual, equal-length upchirps from that position.
DataMatrix = zeros(num_positions_found, N); %creates the datamatrix which will have positions in rows and averaged upchirp in columns
%so far we have the empty data matrix, the empty upchirps_per_pos cell and
%we have a matrix all_upchirp_lengths containing all upchirps

for position_index = 1:num_positions_found
    current_starts = upchirp_starts_per_position{position_index}; %all starts of valid upchirps in this particular pos
    current_ends = upchirp_ends_per_position{position_index};
    num_upchirps = length(current_starts);
    current_upchirps = zeros(num_upchirps, N); %matrix containing upchirps per position with common length N

    for upchirp_index = 1:num_upchirps
        upchirp = data(current_starts(upchirp_index):current_ends(upchirp_index)); %just take whole upchirp
        samples_to_copy = min(length(upchirp), N); %samples to put into matrix current_upchirps
        current_upchirps(upchirp_index, 1:samples_to_copy) = ...
            upchirp(1:samples_to_copy); %fills current_upchirps matrix
        % Remaining entries remain zero when this upchirp is shorter than N.
    end

    upchirps_per_position{position_index} = current_upchirps;

    % Coherent integration: average corresponding samples across repeated
    % upchirps at this one rail position.
    if num_upchirps > 0
        DataMatrix(position_index, :) = mean(current_upchirps, 1); %in this position, mean all the current upchirps along rows -> meaning we reduce it to being one upchirp
    end
end

fprintf('Modal upchirp length N: %d samples\n', N);

%% Task 3c: Repeated upchirps and their coherent integration
integration_position_index = min(1, num_positions_found);
integration_data = upchirps_per_position{integration_position_index};
fast_time_ms = (0:N-1) / Fs * 1e3;

figure('Name', 'Task 3c: coherent upchirp integration');
plot(fast_time_ms, integration_data.', 'Color', [0.65 0.65 0.65]);
hold on;
plot(fast_time_ms, DataMatrix(integration_position_index, :), ...
    'k', 'LineWidth', 1.5);
grid on;
xlabel('Fast time within upchirp (ms)');
ylabel('Radar backscatter');
title(sprintf('Position %d: individual upchirps and integrated result', ...
    integration_position_index));
legend('Individual upchirps', 'Coherent average');

%% Debug check 1: Verify upchirp alignment at one rail position
%{
% Every red marker must lie on the rising sync edge.
debug_position_index = 1;
debug_duration = 0.25; % [s], short enough to see individual chirps
debug_start = position_start(debug_position_index) + guard_samples;
debug_end = min(position_end(debug_position_index), ...
    debug_start + round(debug_duration * Fs));
debug_indices = debug_start:debug_end;
debug_upchirp_starts = upchirp_starts_per_position{debug_position_index};
debug_upchirp_starts = debug_upchirp_starts( ...
    debug_upchirp_starts >= debug_start & debug_upchirp_starts <= debug_end);

fprintf('Debug position %d: %d integrated upchirps total; %d shown.\n', ...
    debug_position_index, ...
    size(upchirps_per_position{debug_position_index}, 1), ...
    length(debug_upchirp_starts));

figure('Name', 'Debug: selected upchirp starts');
subplot(2, 1, 1);
plot(recording_time(debug_indices), sync(debug_indices));
hold on;
plot(recording_time(debug_upchirp_starts), sync(debug_upchirp_starts), ...
    'ro', 'MarkerFaceColor', 'r');
grid on;
ylabel('Sync amplitude');
title('Red markers: selected rising-edge starts of 5 ms upchirps');

subplot(2, 1, 2);
plot(recording_time(debug_indices), data(debug_indices));
hold on;
plot(recording_time(debug_upchirp_starts), data(debug_upchirp_starts), ...
    'ro', 'MarkerFaceColor', 'r');
grid on;
xlabel('Time (s)');
ylabel('Radar backscatter');
title('Same selected starts in the radar-data channel');
%}

%% Step 6: Convert each real IF signal into its analytic signal
% Dimension 2 is fast time/upchirp (the columns). The Hilbert transform therefore
% operates independently on every rail-position row.
DataMatrix_frequency = fft(DataMatrix, [], 2);
H = N / 2;
positive_frequency_data = DataMatrix_frequency(:, 1:H);
DataMatrix = ifft(positive_frequency_data, [], 2);
DataMatrix(isnan(DataMatrix)) = 1e-30;
% The retained H columns come from the positive-frequency FFT bins.
%abs(DataMatrix)    % amplitude
%angle(DataMatrix)  % phase 
% s_analytic(t) = s(t) + H(s(t))*j

% The measured IF phase has the opposite rotation convention to the
% reconstruction in this script. Conjugation keeps the amplitude and
% reverses only the phase sign: angle(conj(s)) = -angle(s).
conjugate_analytic_data = true;
if conjugate_analytic_data
    DataMatrix = conj(DataMatrix); %conj phase of each entry
end

%% Step 7: Apply a Hann window in fast time
% The row window reduces spectral leakage before the later FFT operations.
window = hann(H).';
DataMatrix = DataMatrix .* window; %multiply it into each row (in total num_positions) rows
%% Step 8: Define fast time and rail positions
% Fast-time and cross-range axes, following the lecture convention.
t = linspace(0, Tp, N/2);
L = position_spacing * size(DataMatrix, 1);
xp = linspace(-L/2, L/2, L/position_spacing);
%% Step 9: Calculate the fast-time wavenumber vector
kt = (2*pi*f_start/c) + (2*pi*BW/Tp) * (t/c); % f_0 is the chirp-start frequency

%% Step 10: Plot phase across fast time and rail position
figure;
imagesc(kt, xp, angle(DataMatrix));
set(gca, 'YDir', 'reverse'); % -3 m at the top, +3 m at the bottom.
%ylim([-3, 3]);
xlabel('k_t (rad/m)');
ylabel('Radar position x_p (m)');
title('Phase of Data Matrix');
colorbar;
%% Step 11: Symmetrically zero-pad in cross-range
zpad = 2049;
zero_rows = zeros(zpad, size(DataMatrix, 2));
DataMatrix2 = [zero_rows; DataMatrix; zero_rows];

%% Step 12: Update the padded rail length and positions
L = position_spacing * size(DataMatrix2, 1);
xp = linspace(-L/2, L/2, L/position_spacing);
%% Step 13: Create the cross-range wavenumber vector
delta_kx = 2*pi / (2 * max(xp));
kx = delta_kx * (-(size(xp, 2)-1)/2 : (size(xp, 2)-1)/2);

%% Step 14: Create the 2D cross-range wavenumber matrix
kx_2D = repmat(kx.', [1, N/2]);

%% Step 15: Create the 2D fast-time wavenumber matrix
kt_2D = repmat(kt, [size(xp, 2), 1]);

%% Step 16: Calculate the non-uniform downrange wavenumber matrix
kz_2D = sqrt(4 * kt_2D.^2 - kx_2D.^2);

%% Step 17: Create the uniform downrange wavenumber grid
kz_1D_uni = linspace(min(min(kz_2D)), max(max(kz_2D)), ...
    size(kz_2D, 2));
kz_2D_uni = repmat(kz_1D_uni, [size(xp, 2), 1]);

%% Step 18: Plot the non-uniform and uniform k-space sampling
figure;
scatter(kx_2D(1:10:end), kz_2D_uni(1:10:end), 'x');
hold on;
scatter(kx_2D(1:10:end), kz_2D(1:10:end), 'o');
grid on;
xlabel('k_x (rad/m)');
ylabel('k_z (rad/m)');
title('K-space sampling before and after uniform resampling');
legend('Non-uniform k_z', 'Uniform k_z');

%% Step 19: Perform the along-track FFT
S_B = fftshift(fft(DataMatrix2, [], 1), 1);

%% Step 20: Plot magnitude and phase after the along-track FFT
figure;
imagesc(kt, kx, 20 * log10(abs(S_B)));
set(gca, 'YDir', 'reverse'); % Match the lecture: -k_x at the top.
xlabel('k_t (rad/m)');
ylabel('k_x (rad/m)');
title('Magnitude after Along-Track FFT');
clim([-20, 20]);
colorbar;

figure;
imagesc(kt, kx, angle(S_B));
set(gca, 'YDir', 'reverse'); % Match the lecture: -k_x at the top.
xlabel('k_t (rad/m)');
ylabel('k_x (rad/m)');
title('Phase after Along-Track FFT');
colorbar;

%% Step 21: Perform Stolt interpolation onto the uniform k_z grid
S_B2 = zeros(size(S_B));
for x_index = 1:size(S_B, 1)
    S_B2(x_index, :) = interp1( ...
        kz_2D(x_index, :), S_B(x_index, :), kz_1D_uni);
end
S_B2(isnan(S_B2)) = 1e-30;

%% Step 22: Plot the phase after Stolt interpolation
figure;
imagesc(kz_1D_uni, kx, angle(S_B2));
set(gca, 'YDir', 'reverse');
xlabel('k_z (rad/m)');
ylabel('k_x (rad/m)');
title('Phase After Stolt Interpolation');
colorbar;

%% Step 23: Perform the 2-D inverse FFT
% IFFT along k_x (rows) returns to cross-range x; IFFT along k_z
% (columns) returns to down-range z.
ft_1 = ifft(S_B2, [], 1);
ft_2 = ifft(ft_1, [], 2);

%% Step 24: Flip, rotate, create indices, and truncate
% This is the lecture order: calculate the physical extents before the
% rotation, then rotate -90 degrees and flip left/right.
delta_fz = c * (max(kz_1D_uni) - min(kz_1D_uni)) / (4*pi);
Rmax = (N/2) * c / (2 * delta_fz);
Rail_Rmax = size(ft_2, 1) * position_spacing;

d_range_1 = 1;
d_range_2 = floor(Rmax / 2);
c_range_1 = -10;
c_range_2 = 10;

ft_2 = fliplr(rot90(ft_2, -1));

d_index_1 = ceil((size(ft_2, 1) / Rmax) * d_range_1);
d_index_2 = ceil((size(ft_2, 1) / Rmax) * d_range_2);
c_index_1 = ceil((size(ft_2, 2) / Rail_Rmax) * ...
    (c_range_1 + (Rail_Rmax / 2)));
c_index_2 = ceil((size(ft_2, 2) / Rail_Rmax) * ...
    (c_range_2 + (Rail_Rmax / 2)));

%{
% Diagnostic only: the red rectangle is exactly the region selected below.
% Cropping can choose a wrong region, but cannot change values inside it.
figure('Name', 'Debug: Step 24 crop selection');
ft_2_dB = 20 * log10(abs(ft_2) / max(abs(ft_2(:))));
imagesc(ft_2_dB);
set(gca, 'YDir', 'reverse');
hold on;
rectangle('Position', [c_index_1, d_index_1, ...
    c_index_2 - c_index_1, d_index_2 - d_index_1], ...
    'EdgeColor', 'r', 'LineWidth', 2);
xlabel('Cross-range sample index after rotation');
ylabel('Down-range sample index after rotation');
title('Red box: exact Step 24 region used for the final image');
colorbar;
%}

truncated_data_matrix = ft_2(d_index_1:d_index_2, c_index_1:c_index_2);

% Conjugation corrects the fast-time phase sign, but also reverses the
% slow-time phase sign. Mirror only the final image columns to restore
% the physical left/right cross-range orientation; do not transpose it.
truncated_data_matrix = fliplr(truncated_data_matrix);

%% Step 25: Create the down-range and cross-range image axes
% Signed down-range convention used in the lecture RMA image.
downrange = linspace(-d_range_1, -d_range_2, ...
    size(truncated_data_matrix, 1));
crossrange = linspace(c_range_1, c_range_2, ...
    size(truncated_data_matrix, 2));

%% Step 26: Apply range-amplitude correction
% Each row has one down-range value. Its squared value is applied across
% every cross-range column to compensate range-dependent spreading loss.
truncated_data_matrix = truncated_data_matrix .* (downrange.'.^2);

%% Step 27: Convert to dB and plot the final SAR image
SAR_image_dB = 20 * log10(abs(truncated_data_matrix));

figure;
imagesc(crossrange, downrange, SAR_image_dB, ...
    [max(max(SAR_image_dB)) - 25, max(max(SAR_image_dB))]);
xlabel('Cross-range (m)');
ylabel('Down-range (m)');
title('Final SAR Image');
colorbar;
