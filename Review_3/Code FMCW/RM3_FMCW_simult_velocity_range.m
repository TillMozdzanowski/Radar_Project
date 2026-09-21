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

T = (start_idx - 1) / Fs; %timestamp of each up chirp start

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

[f_b_upchirp, T_up] = calc_f(data_matrix,T,N,Fs);


%DOWNCHIRP
%downchirp
data_matrix_downchirp = zeros(M, N);
for k = 1:M

    idx = start_idx(k) + N : start_idx(k) + 2*N - 1;

    % Only use complete down-chirps
    if idx(end) <= length(data)
        data_matrix_downchirp(k,:) = data(idx);
    %so last downchirp not taken
    end
end

% Process down-chirp data and combine with up-chirp estimates
[f_b_downchirp, T_down] = calc_f(data_matrix_downchirp,T,N,Fs);

%velocity = difference, range = average
f_R = (f_b_upchirp + f_b_downchirp)/2;

f_V = (f_b_upchirp - f_b_downchirp)/2;

% Range axis

BW = f_stop-f_start;                   % chirp bandwidth [Hz]

% Convert beat-frequency estimates to range and velocity traces
r_trace = c * f_R*N ./ (2*BW*Fs);
v_trace = lambda * f_V / 2;

r_smooth = movmean(r_trace,10);
v_smooth = movmean(v_trace,100);


%plot
figure;

subplot(2,1,1);

plot(T_up, r_trace, 'LineWidth', 1.2);
hold on;
plot(T_up, r_smooth, 'Color', [0.3 0.75 1], 'LineWidth', 1.5);


xlabel('Time (s)');
ylabel('Range (m)');
title('Range of Strongest Scatterer vs Time');
grid on;
legend('Range' ,'moving average Range');


subplot(2,1,2);

plot(T_down, v_trace, 'LineWidth', 1.2);
hold on;
plot(T_down, v_smooth, 'Color', [0.3 0.75 1], 'LineWidth', 1.5);

xlabel('Time (s)');
ylabel('Velocity (m/s)');
title('Velocity of Strongest Scatterer vs Time');
grid on;
ylim([-10,10]);
legend('Velocity', 'moving average Velocity');





%func calc it 
function [f_trace, T_vec] = calc_f(data_matrix, T,N,Fs)
    %clutter rejection

    column_mean = mean(data_matrix, 1); %take mean across each column
    
    data_MS = data_matrix - column_mean;
    %data_MS = data_matrix;
    
    %step 6
    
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
    
    %Y_norm = Y_half - max(Y_half(:)); 
    Y_norm = Y_half - max(Y_half, [], 2);

     % index of peak magnitude in each column
    idxMax = takemax(Y_norm);

    F = linspace(0, Fs/2, Nfft/2);  % range axis
    f_trace_wiggle = F(idxMax); % corresponding velocity for each 
    f_smooth = movmean(f_trace_wiggle, 20);
    f_trace = f_smooth;

    T_2MTI = T(2:end);
    T_3MTI = T(3:end);
    T_vec = T_2MTI;

end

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