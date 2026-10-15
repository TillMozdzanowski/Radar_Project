%% SFCW processing - Lecture 7, slide 25
%recordingFile = '../../../../RM6_recordings/data.dat';
recordingFile = '../../../../RM6_recordings/data_wall_2m.dat';
Fs = 1e6;
frequencyStep = 2e6;
samplesPerBurst = 50000;
numSteps = 251;
trimSamples = round(0.005*Fs); % exclude 5 ms at each edge of the nominal burst
c = 3e8;

%% 1. Import the complex GNU Radio recording (float32 I,Q)
fid = fopen(recordingFile, 'rb');
if fid < 0
    error('Cannot open recording: %s', recordingFile);
end
data = fread(fid, [2 Inf], '*single');
fclose(fid);
y = data(1,:) + 1j*data(2,:);
clear data;

%% 2. Find bursts, excluding the idle gaps
blockSize = round(0.001*Fs); % 1 ms blocks for detection only
blockCount = floor(numel(y)/blockSize);
envelope = mean(abs(reshape(y(1:blockCount*blockSize), blockSize, [])), 1);
envelope = movmedian(envelope, 3);
sortedEnvelope = sort(envelope);
noiseLevel = sortedEnvelope(max(1, round(0.2*blockCount)));
burstLevel = sortedEnvelope(max(1, round(0.9*blockCount)));
threshold = noiseLevel + 0.10*(burstLevel-noiseLevel); % retain weak bursts in the wall recording
% You can replace threshold with a fixed value after inspecting the first plot.
edges = diff([false envelope > threshold false]);
burstStart = (find(edges == 1)-1)*blockSize+1;
burstEnd = (find(edges == -1)-1)*blockSize;
burstLength = burstEnd-burstStart+1;
keep = burstLength >= 0.5*samplesPerBurst & burstLength <= 1.5*samplesPerBurst;
burstStart = burstStart(keep);
burstEnd = burstEnd(keep);
N = numel(burstStart);

% Show the selected intervals before assigning them to frequency steps.
figure('Name', 'SFCW processing');
tiledlayout(3,1);
nexttile;
plot(((0:blockCount-1)+0.5)*blockSize/Fs, envelope); hold on;
yline(threshold, '--', 'Threshold');
plot((burstStart-1)/Fs, envelope(ceil(burstStart/blockSize)), 'o');
xlabel('Time (s)'); ylabel('Mean |I+jQ|');
title(sprintf('Burst detection: %d / %d steps', N, numSteps)); grid on;
if N == 0
    warning('No bursts detected. Lower threshold and rerun.');
    return;
end
if N ~= numSteps
    warning(['Detected %d of %d bursts. Showing the IFFT by bin index; ' ...
        'range in meters cannot be verified with missing frequency steps.'], N, numSteps);
end

%% 3. Mean complex I/Q of each burst, then IFFT across frequency steps
IQ = complex(zeros(1,N));
for k = 1:N
    % Threshold crossings include burst edges. Average the central steady
    % portion of the nominal 50000-sample burst, preserving complex phase.
    center = floor((burstStart(k)+burstEnd(k))/2);
    halfLength = floor(min(samplesPerBurst, burstEnd(k)-burstStart(k)+1)/2);
    firstSample = center-halfLength+1+trimSamples;
    lastSample = center+halfLength-trimSamples;
    IQ(k) = mean(double(y(firstSample:lastSample)));
end
rangeProfile = ifft(IQ, [], 2); % one row = one sweep, columns = frequencies
rangeMeters = [];
if N == numSteps
    rangeMeters = (0:N-1)*c/(2*N*frequencyStep);
    fprintf('Detected %d bursts; unambiguous range %.1f m; range bin spacing %.3f m.\n', ...
        N, c/(2*frequencyStep), c/(2*N*frequencyStep));
else
    fprintf('Detected %d bursts; displaying %d provisional IFFT bins.\n', N, N);
end

%% 4. Plot burst selection, mean I/Q, and range profile
nexttile;
plot(0:N-1, real(IQ), 0:N-1, imag(IQ));
xlabel('Frequency step index'); ylabel('Mean burst amplitude');
legend('I','Q'); grid on;
nexttile;
if N == numSteps
    plot(rangeMeters, abs(rangeProfile));
    xlabel('Range (m)');
    title(sprintf('Range profile - %d detected steps', N));
    xlim([0 c/(2*frequencyStep)]);
else
    plot(0:N-1, abs(rangeProfile));
    xlabel('IFFT bin index (range unverified)');
    title(sprintf('Provisional IFFT - %d / %d detected steps', N, numSteps));
end
ylabel('Magnitude'); grid on;

%% Additional range-axis plot (assumes detected bursts are consecutive steps)
estimatedRangeMeters = (0:N-1)*c/(2*N*frequencyStep);
figure('Name', 'SFCW IFFT bins converted to range');
rangeMagnitude = abs(rangeProfile);
relativeMagnitudeDB = 20*log10(max(rangeMagnitude/max(max(rangeMagnitude), realmin), realmin));
plot(estimatedRangeMeters, relativeMagnitudeDB);
xlabel('Range (m)'); ylabel('Magnitude relative to maximum (dB)');
if N == numSteps
    title('Range profile');
else
    title(sprintf('Estimated range - %d / %d steps; assumes consecutive frequencies', ...
        N, numSteps));
end
xlim([0 c/(2*frequencyStep)]); grid on;
