clear;
clc;
close all;

% Audio upload
[y, Fs] = audioread('../../../FMCW_range_test_akshai.m4a');
disp(size(y))
disp(Fs)
data = y(:,1);
sync = y(:,2);

%Params
c        = 3e8;
fc = 2.45e9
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
%trafo = trafo .* win_hann;


Nfft = 4*N;
% Original data
Y = ifft(trafo, Nfft, 2);

Y_dB = 20*log10(abs(Y) + eps);
Y_half   = Y_dB(:, 1:Nfft/2);

%Y_norm = Y_half - max(Y_half(:)); 
Y_norm = Y_half - max(Y_half, [], 2);

% Range axis
BW = f_stop-f_start;                    % chirp bandwidth [Hz]

delta_R = c / (2 * BW);       % range resolution [m]

R_max = N * delta_R / 2      % maximum range [m]

R = linspace(0, R_max, Nfft/2);  % range axis
R_step = R(5)-R(4)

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
caxis([-3 0]); 

%taking the strongest 
idxMax = takemax(Y_norm);   % index of peak magnitude in each column
r_trace = R(idxMax); % corresponding velocity for each 
r_smooth = movmean(r_trace, 5); %moving average

size(r_trace)
size(T_final.')
% Two-point finite-difference velocity
v_fd = diff(movmean(r_smooth,10)) ./ diff(T_final.'); %(R2-R1)/(T2-T1) %take r_trace because r_smooth is less precise

v_fd = checksanity(v_fd);
v_smooth = movmean(v_fd,100);
% Time vector for the velocity samples
T_velocity = T_final(2:end);


%plot
figure;

subplot(2,1,1);

plot(T_final, r_trace, 'LineWidth', 1.2);
hold on;
plot(T_final, r_smooth, 'Color', [0.3 0.75 1], 'LineWidth', 1.5);

xlabel('Time (s)');
ylabel('Range (m)');
title('Range of Strongest Scatterer vs Time');
grid on;
legend('Range' ,'moving average Range');


subplot(2,1,2);

plot(T_velocity, v_fd, 'LineWidth', 1.2);
hold on;
plot(T_velocity, v_smooth, 'Color', [0.3 0.75 1], 'LineWidth', 1.5);

xlabel('Time (s)');
ylabel('Velocity (m/s)');
title('Velocity of Strongest Scatterer vs Time');
grid on;
ylim([-10 10]);
legend('Velocity', 'moving average Velocity');




%%functios
function idxMax = takemax(Y_norm) %max bin of each column of matrix

    [~, idxMax_raw] = max(Y_norm, [], 2);

    % ---------------------------------------------------------
    % Peak jump rejection / confirmation
    % ---------------------------------------------------------
    
    maxJumpBins = 20;      % maximum allowed jump without confirmation
    windowSize  = 8;       % number of chirps used for confirmation
    minOccur    = 5;       % candidate must appear at least this many times
    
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

function idxMax = takemaxeasy(Y_norm) %max bin of each column of matrix
    [~, idxMax] = max(Y_norm, [], 2);% index of peak magnitude in each column
end

function idxMax = checksanity(idxMax_raw) %sanity function. check if jump makes sense

    % ---------------------------------------------------------
    % Peak jump rejection / confirmation
    % ---------------------------------------------------------
    
    maxJumpBins = 7;      % maximum allowed jump without confirmation
    windowSize  = 30;       % number of chirps used for confirmation
    minOccur    = 15;       % candidate must appear at least this many times
    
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
            tolerance = 2;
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