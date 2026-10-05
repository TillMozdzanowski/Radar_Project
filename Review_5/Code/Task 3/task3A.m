clear;
clc;
close all;

% Radar and preprocessing parameters
c        = 3e8;
fc       = 5.8e9;
lambda   = c / fc;
applyVelocityFilter = true; % set false to bypass the 0-50 m/s filter
maxVelocity = 10;           % maximum retained speed [m/s]
dopplerCutoffHz = 2 * maxVelocity / lambda;

% Audio upload: form a complex baseband signal for signed Doppler.
[I, Fs] = audioread(['../../../../Recordings_RM5/1a_mico_re.wav']);
[Q, FsQ] = audioread(['../../../../Recordings_RM5/1a_mico_im.wav']);
if Fs ~= FsQ
    error('The I and Q recordings must have the same sample rate.');
end
I = I(:,1);
Q = Q(:,1);
% Use I - 1j*Q instead if this convention labels a known motion backwards.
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

d = designfilt('bandstopiir', ...
    'FilterOrder', 4, ...
    'HalfPowerFrequency1', 98, ...
    'HalfPowerFrequency2', 102, ...
    'SampleRate', Fs);

%y = filtfilt(d, y);

%Velocity measurement 1 test
% clear; close all; clc;

Tp = 0.1;      % processing chunk length [s]

% Spectrogram
N  = round(Tp * Fs); %round number of samples
win      = hann(N);
N_chunk = N;
%win      = N_chunk;
%win = ones(N_chunk,1);
noverlap = 0; %round(N_chunk/2); %overlap in windows
Nfft     = 4 * N_chunk; %zero padding *4
M = floor(length(y)/N);
y_MS = y - mean(y);


%[S1, F1, T1] = spectrogram(y_MS, win, noverlap, Nfft, Fs);
S = zeros(Nfft, M);
for k = 1:M
        i_M = (k-1)*N_chunk + (1:N_chunk); %index is a vector containing one whole row
        chunk = y(i_M); %row
        chunk_MS = chunk - mean(chunk);

        chunk_win = chunk_MS .* win; %element wise multiplication

        Y = fftshift(fft(chunk_win, Nfft));
        S(:,k) = Y; % full signed-frequency spectrum
end

F = (-Nfft/2:Nfft/2-1)' * (Fs/Nfft); % centred signed-frequency axis
T = ((0:M-1) * N_chunk +N_chunk/2) / Fs;
%T = ((0:M-1) * N_chunk + N_chunk/2) / Fs;

% Type 1 and 2 normalization (1 - Global Matrix, 2 - Row-by-Row)
%P = 20*log10(abs(S) / max(abs(S(:))) + eps) ;
P = 20*log10(abs(S) ./ max(abs(S),[],1) + eps);   % note: max(...,1) = per-column


%P1 = 20*log10(abs(S1) / max(abs(S1(:))) + eps) ;
%P1 = 20*log10(abs(S1) ./ max(abs(S1),[],1) + eps);

% frequency axis to velocity
V = lambda * F / 2;
%V1 = lambda * F1 / 2;



% Plot
figure;
imagesc(V, T, P.');

set(gca,"YDir", "reverse")

ylabel('Time (s)');
xlabel('Velocity (m/s)');
title('Signed Velocity-Time Spectrogram');
colorbar;
xlim([-10 10]);
caxis([-5 0]); 

%taking the strongest 
vMin = 0.1;  % reject stationary leakage close to zero velocity [m/s]
vMax = 50;   % physically plausible maximum target speed [m/s]
valid = abs(V) >= vMin & abs(V) <= vMax;
validIndices = find(valid);

[~, localIndex] = max(P(valid, :), [], 1);
idxMax = validIndices(localIndex); % index of strongest valid peak per time frame
%idxMax = checksanity(idxMax); % disabled: real direction changes can be large jumps
v_trace = V(idxMax); % corresponding signed velocity for each time frame
v_smooth = movmean(v_trace, 3); %moving average

figure;
plot(T, v_trace, 'LineWidth', 1.2);
hold on;
plot(T, v_smooth, 'Color', [0.3 0.75 1], 'LineWidth', 1.5);

xlabel('Time (s)');
ylabel('Velocity (m/s)');
title('Signed Velocity of Strongest Scatterer vs Time');
grid on;
%xlim([0 ]);
legend('Original', 'moving average');

% Plot
%figure;
%imagesc(V1, T1, P1.');

%set(gca,"YDir", "reverse")

%ylabel('Time (s)');
%xlabel('Velocity (m/s)');
%title('Velocity-Time Spectrogram');
%colorbar;
%xlim([0 10]);
%caxis([-50 0]); 

%taking the strongest 
%[~, idxMax] = max(P1, [], 1);   % index of peak magnitude in each column
%v_trace = V1(idxMax); % corresponding velocity for each 
%figure;
%plot(T1, v_trace, 'LineWidth', 1.2); 
%xlabel('Time (s)'); 
%ylabel('Velocity (m/s)');
%title('Velocity of Strongest Scatterer vs Time'); 
%grid on;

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
    
    maxJumpBins = 500;      % maximum allowed jump without confirmation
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
