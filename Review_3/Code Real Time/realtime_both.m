%% ============================================================
%  REAL-TIME RADAR DATA ACQUISITION
%  Rolling buffer + full-buffer plotting
% =============================================================

clear;
clc;
close all;

%% USER SETTINGS

Fs = 48000;
chunkDuration = 0.2;
samplesPerChunk = Fs * chunkDuration;

% Number of 1-second chunks in the rolling buffer
numChunksToProcess = 5;

% Select operating mode:
%
%   "Raw"  -> raw sound-card signals
%   "CW"   -> CW velocity processing
%   "FMCW" -> FMCW range processing
%
operatingMode = "CW";

% Sound-card device
%deviceName = "Default";
deviceName = "USB Advanced Audio Device";

% CW velocity plot limits
velocityYMin = 0;
velocityYMax = 10;

% FMCW graph limits
fmcwTimeMin = 0;
fmcwTimeMax = 1;

fmcwRangeMin = 0;
fmcwRangeMax = 20;

%% ---------------- AUDIO DEVICE -----------------------------

deviceReader = audioDeviceReader( ...
    'Device', deviceName, ...
    'SampleRate', Fs, ...
    'SamplesPerFrame', samplesPerChunk, ...
    'NumChannels', 2);


%% ---------------- BUFFER TIME AXIS -------------------------

% Total time shown on the plot

bufferDuration = numChunksToProcess * chunkDuration;

tBuffer = (0:(numChunksToProcess*samplesPerChunk)-1) / Fs;


%% ---------------- ROLLING BUFFER ---------------------------

buffer = cell(1, numChunksToProcess);

numChunksStored = 0;
chunkNumber = 0;


%% ---------------- FIGURE -----------------------------------

if operatingMode == "Raw"

    fig = figure( ...
        'Name', 'Real-Time Radar Acquisition', ...
        'NumberTitle', 'off');

    % Channel 1
    subplot(2,1,1);

    hCh1 = plot( ...
        tBuffer, ...
        zeros(size(tBuffer)));

    xlabel('Time [s]');
    ylabel('Amplitude');
    title('Channel 1');

    grid on;
    xlim([0 bufferDuration]);


    % Channel 2
    subplot(2,1,2);

    hCh2 = plot( ...
        tBuffer, ...
        zeros(size(tBuffer)));

    xlabel('Time [s]');
    ylabel('Amplitude');
    title('Channel 2');

    grid on;
    xlim([0 bufferDuration]);


elseif operatingMode == "CW"

    fig = figure( ...
        'Name', 'Real-Time CW Radar', ...
        'NumberTitle', 'off');


    % ---------------------------------------------------------
    % CW VELOCITY PLOT
    % ---------------------------------------------------------

    subplot(2,1,1);

    hVelocity = plot( ...
        NaN, NaN, ...
        'LineWidth', 1.5);

    xlabel('Time [s]');
    ylabel('Velocity [m/s]');

    title('CW Velocity');

    grid on;


    % ---------------------------------------------------------
    % SPECTROGRAM
    % ---------------------------------------------------------

    subplot(2,1,2);

    hSpectrogram = imagesc( ...
        [0 bufferDuration], ...
        [0 500], ...
        zeros(2,2));

    axis xy;

    xlabel('Time [s]');
    ylabel('Doppler Frequency [Hz]');

    title('CW Doppler Spectrogram');

    colorbar;

    grid on;

    ylim([0 500]);


elseif operatingMode == "FMCW"

    fig = figure( ...
        'Name', 'Real-Time FMCW Radar', ...
        'NumberTitle', 'off');

    subplot(2,1,1);

    xlabel('Range [m]');
    ylabel('Time [s]');
    title('FMCW Range-Time Spectrogram');

    grid on;


    subplot(2,1,2);

    xlabel('Time [s]');
    ylabel('Range [m]');
    title('Strongest Scatterer Range');

    grid on;

end


disp("Streaming started.");
disp("Close the figure to stop.");

%% ============================================================
% ACQUISITION LOOP
% ============================================================

while ishandle(fig)

    %% --------------------------------------------------------
    % Acquire one 1-second chunk
    % ---------------------------------------------------------

    [currentChunk, numOverrun] = deviceReader();

    [numSamples, numChannels] = size(currentChunk);

    chunkNumber = chunkNumber + 1;

    %fprintf( ...
    %    'Chunk %d: %d samples x %d channels\n', ...
    %    chunkNumber, ...
    %    numSamples, ...
    %    numChannels);


    %% --------------------------------------------------------
    % Check channels
    % ---------------------------------------------------------

    if numChannels < 2

        warning('Only %d channel received.', numChannels);

        continue;

    end


    %% --------------------------------------------------------
    % Add chunk to rolling buffer
    % ---------------------------------------------------------

    if numChunksStored < numChunksToProcess

        % Buffer is still filling

        numChunksStored = numChunksStored + 1;

        buffer{numChunksStored} = currentChunk;

    else

        % Buffer is full.
        %
        % Shift everything one position to the left:
        %
        % [1 2 3 4 5]
        %
        % becomes
        %
        % [2 3 4 5 _]

        buffer(1:end-1) = buffer(2:end);

        % Add newest chunk

        buffer{end} = currentChunk;

    end


        %% --------------------------------------------------------
        % Combine current rolling buffer
        % ---------------------------------------------------------

        currentBuffer = vertcat( ...
            buffer{1:numChunksStored});


        %% --------------------------------------------------------
        % RAW MODE DISPLAY
        % ---------------------------------------------------------

        if operatingMode == "Raw"

            bufferCh1 = currentBuffer(:,1);
            bufferCh2 = currentBuffer(:,2);

            tCurrent = (0:length(bufferCh1)-1) / Fs;


            set(hCh1, ...
                'XData', tCurrent, ...
                'YData', bufferCh1);

            set(hCh2, ...
                'XData', tCurrent, ...
                'YData', bufferCh2);


            subplot(2,1,1);
            title(sprintf( ...
                'Channel 1 | %d / %d chunks', ...
                numChunksStored, ...
                numChunksToProcess));


            subplot(2,1,2);
            title(sprintf( ...
                'Channel 2 | %d / %d chunks', ...
                numChunksStored, ...
                numChunksToProcess));

        end


    %% --------------------------------------------------------
    % Process once the rolling buffer is full
    % ---------------------------------------------------------

    if numChunksStored == numChunksToProcess


        %fprintf('\n');
        %fprintf('========================================\n');
%
        %fprintf( ...
        %    'Processing rolling buffer: %d chunks (%d seconds)\n', ...
        %    numChunksToProcess, ...
        %    bufferDuration);
%
        %fprintf('========================================\n');


        %% Combine buffer for processing

        processingBuffer = currentBuffer;


        %fprintf( ...
        %    'Processing buffer size: %d samples x %d channels\n', ...
        %    size(processingBuffer,1), ...
        %    size(processingBuffer,2));


        %% ----------------------------------------------------
        % PROCESSING MODE
        % -----------------------------------------------------

        switch operatingMode

            case "Raw"

                % Raw mode
                % No processing yet


            case "CW"

                % ---------------------------------------------------------
                % Get Channel 1 from rolling buffer
                % ---------------------------------------------------------

                data = processingBuffer(:,1);

                N = size(data,1);


                % ---------------------------------------------------------
                % CW velocity
                % ---------------------------------------------------------

                velocity = CW_SP(data, N, Fs);

                fprintf('CW velocity: %.3f m/s\n', velocity);


                % ---------------------------------------------------------
                % Store velocity history
                % ---------------------------------------------------------

                if ~exist('timeHistory','var')
                
                    timeHistory = [];
                    velocityHistory = [];
                
                end
            
                currentTime = chunkNumber * chunkDuration;
            
                timeHistory(end+1) = currentTime;
                velocityHistory(end+1) = velocity;
            
            
                % ---------------------------------------------------------
                % Update velocity plot
                % ---------------------------------------------------------
            
                subplot(2,1,1);
            
                set(hVelocity, ...
                    'XData', timeHistory, ...
                    'YData', velocityHistory);
            
                xlim([max(0,currentTime-30), max(30,currentTime+1)]);
                ylim([velocityYMin velocityYMax]);
            
            
                % ---------------------------------------------------------
                % Calculate spectrogram
                % ---------------------------------------------------------
            
                % Window length for spectrogram
                spectrogramWindow = round(0.5 * Fs);
            
                % 50% overlap
                spectrogramOverlap = round(0.25 * Fs);
            
                % FFT size
                spectrogramNfft = 4 * spectrogramWindow;
            
            
                [S,F,T] = spectrogram( ...
                    data, ...
                    hann(spectrogramWindow), ...
                    spectrogramOverlap, ...
                    spectrogramNfft, ...
                    Fs);
            
            
                % Magnitude in dB
                S_dB = 20*log10(abs(S) + eps);
            
            
                % ---------------------------------------------------------
                % Update spectrogram
                % ---------------------------------------------------------
            
                subplot(2,1,2);
            
                set(hSpectrogram, ...
                    'XData', T, ...
                    'YData', F, ...
                    'CData', S_dB);
            
                axis xy;
            
                xlim([0 bufferDuration]);
            
                ylim([0 Fs/2]);
            
                title(sprintf( ...
                    'CW Doppler Spectrogram | %d s buffer', ...
                    numChunksToProcess));
            
            
                drawnow limitrate;


            case "FMCW"

                % ---------------------------------------------------------
                % FMCW PARAMETERS
                % ---------------------------------------------------------

                c = 3e8;
                fc = 2.4e9;
                lambda = c / fc;

                BW = 100e6;


                % ---------------------------------------------------------
                % Get radar data and synchronization signal
                % ---------------------------------------------------------

                data = processingBuffer(:,1);
                sync = processingBuffer(:,2);


                % ---------------------------------------------------------
                % Detect up-chirps using synchronization signal
                % ---------------------------------------------------------

                threshold = 0;

                sync_pulse = sync > threshold;


                % Find start and end of each synchronization pulse

                start_idx = find( ...
                    diff([0; sync_pulse]) == 1);

                end_idx = find( ...
                    diff([sync_pulse; 0]) == -1);


                % ---------------------------------------------------------
                % Determine typical chirp length
                % ---------------------------------------------------------

                if isempty(start_idx) || isempty(end_idx)
                
                    fprintf('No FMCW chirps detected.\n');
                
                    break;
                
                end
            
            
                N = mode(end_idx - start_idx + 1);
            
            
                % Number of detected chirps
            
                M = length(start_idx);
            
            
                % ---------------------------------------------------------
                % Keep only complete chirps
                % ---------------------------------------------------------
            
                validStart = start_idx + N - 1 <= length(data);
            
                start_idx = start_idx(validStart);
            
                M = length(start_idx);
            
            
                if M < 3
                
                    fprintf('Not enough complete FMCW chirps.\n');
                
                    break;
                
                end
            
            
                % ---------------------------------------------------------
                % Put each chirp into a row
                % ---------------------------------------------------------
            
                data_matrix = zeros(M,N);
            
                for k = 1:M
                
                    data_matrix(k,:) = ...
                        data(start_idx(k):start_idx(k)+N-1);
                
                end
            
            
                % ---------------------------------------------------------
                % Clutter rejection
                % ---------------------------------------------------------
            
                column_mean = mean(data_matrix,1);
            
                data_MS = data_matrix - column_mean;
            
            
                % ---------------------------------------------------------
                % 2-pulse MTI
                % ---------------------------------------------------------
            
                data_2MTI = ...
                    data_MS(2:end,:) - data_MS(1:end-1,:);
            
                trafo = data_2MTI;
            
            
                % ---------------------------------------------------------
                % Range processing
                % ---------------------------------------------------------
            
                Nfft = 4*N;
            
                Y = ifft( ...
                    trafo, ...
                    Nfft, ...
                    2);
            
            
                Y_dB = 20*log10(abs(Y) + eps);
            
                Y_half = Y_dB(:,1:Nfft/2);
            
            
                % Normalize each chirp
            
                Y_norm = ...
                    Y_half - max(Y_half,[],2);
            
            
                % ---------------------------------------------------------
                % Range axis
                % ---------------------------------------------------------
            
                delta_R = c/(2*BW);
            
                R_max = N*delta_R/2;
            
                R = linspace( ...
                    0, ...
                    R_max, ...
                    Nfft/2);
            
            
                % ---------------------------------------------------------
                % Time axis
                % ---------------------------------------------------------
            
                T = (start_idx - 1)/Fs;
            
                T_final = T(2:end);
            
            
                % ---------------------------------------------------------
                % Update range-time spectrogram
                % ---------------------------------------------------------

                subplot(2,1,1);

                imagesc(T_final, R, Y_norm.');

                axis xy;

                xlabel('Time [s]');
                ylabel('Range [m]');

                title('FMCW Range-Time Spectrogram');

                colorbar;

                xlim([fmcwTimeMin fmcwTimeMax]);
                ylim([fmcwRangeMin fmcwRangeMax]);

                caxis([-3 0]);


                % ---------------------------------------------------------
                % Strongest scatterer
                % ---------------------------------------------------------

                [~, idxMax] = max(Y_norm, [], 2);

                r_trace = R(idxMax);

                r_smooth = movmean(r_trace, 5);


                % ---------------------------------------------------------
                % Range of strongest scatterer
                % ---------------------------------------------------------

                subplot(2,1,2);

                plot( ...
                    T_final, ...
                    r_trace, ...
                    'LineWidth', 1.2);

                hold on;

                plot( ...
                    T_final, ...
                    r_smooth, ...
                    'LineWidth', 1.5);

                hold off;

                xlabel('Time [s]');
                ylabel('Range [m]');

                title('Range of Strongest Scatterer');

                grid on;

                xlim([fmcwTimeMin fmcwTimeMax]);
                ylim([fmcwRangeMin fmcwRangeMax]);

                legend( ...
                    'Original', ...
                    'Moving average');


                drawnow limitrate;

        end


        %fprintf('Processing complete.\n\n');

    end

end


%% ---------------- CLEANUP ----------------------------------

release(deviceReader);

disp("Streaming stopped.");


%% ---------------- SAVE BUFFER ------------------------------

save( ...
    'realtime_radar_buffer.mat', ...
    'buffer', ...
    'Fs', ...
    'chunkDuration', ...
    'operatingMode');

disp("Buffer saved.");

%% ============================================================
% CW VELOCITY PROCESSING
% ============================================================

function velocity = CW_SP(y, N, Fs)

    % Window
    win = hann(N);

    % Zero-padding
    Nfft = 4 * N;

    % Radar parameters
    c = 3e8;
    fc = 2.445e9;
    lambda = c / fc;


    % Remove DC component
    y_MS = y - mean(y);

    % Apply Hann window
    y_win = y_MS .* win;

    % FFT
    Y = fft(y_win, Nfft);

    % Keep positive frequencies
    S = Y(1:Nfft/2 + 1);

    % Frequency axis
    F = (0:Nfft/2)' * (Fs/Nfft);


    % Normalize magnitude
    P = 20*log10(abs(S) / max(abs(S(:))) + eps);


    % Frequency → velocity
    V = lambda * F / 2;


    % Find strongest Doppler component
    [~, idxMax] = max(P);

    velocity = V(idxMax);

end