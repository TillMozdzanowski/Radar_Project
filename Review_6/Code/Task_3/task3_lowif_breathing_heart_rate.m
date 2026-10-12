%% Review Meeting 6 - Task 3: Low-IF CW breathing-rate processing
% This script expects the I and Q WAV recordings from the OUTPUT of the
% Multiply Conjugate block in GNU Radio. It therefore converts phase to
% range variation; it does not estimate Doppler velocity.

clear;
clc;
close all;

%% Recording selection
% Set these two paths to the files exported by the Low-IF flowgraph.
% The Wav File Sink must use float samples. Leave I_Q_SIGN = -1 for the
% convention used in the earlier CW scripts; change it to +1 only if a
% known outward chest motion is plotted with the opposite sign.

%fileI = '../../../../RM6_recordings/RM6_task3_re.wav';
%fileQ = '../../../../RM6_recordings/RM6_task3_im.wav';

%fileI = '../../../../RM6_recordings/RM6_task3_noif_re.wav';
%fileQ = '../../../../RM6_recordings/RM6_task3_noif_im.wav';

fileI = '../../../../RM6_recordings/RM6_task3_hr_re.wav';
fileQ = '../../../../RM6_recordings/RM6_task3_hr_im.wav';

%fileI = '../../../../RM6_recordings/RM6_task3_hr_till_re.wav';
%fileQ = '../../../../RM6_recordings/RM6_task3_hr_till_re.wav';

I_Q_SIGN = -1;

if strlength(fileI) == 0 || strlength(fileQ) == 0
    error(['Set fileI and fileQ to the recorded I and Q WAV files. ' ...
           'These must be recorded after the Multiply Conjugate block.']);
end

%% Radar and processing parameters
c = 3e8;
fc = 5.8e9;                 % RF carrier frequency [Hz]
phaseToRange = c/(4*pi*fc); % metres per radian

lowpassHz = 20;             % reject high-frequency phase noise before angle()
analysisFs = 100;           % sufficient for breathing or heart-rate analysis

% Select exactly one mode. Change only this line to switch analyses.
measurementMode = 'heart';  % 'breathing' or 'heart'
switch lower(measurementMode)
    case 'breathing'
        activeBandHz = [0.08, 0.70];  % 5 to 42 breaths/min
        modeLabel = 'Breathing';
        rateUnit = 'breaths';
    case 'heart'
        activeBandHz = [0.667, 3.0];    % 40 to 180 beats/min
        modeLabel = 'Heart';
        rateUnit = 'beats';
    otherwise
        error('measurementMode must be ''breathing'' or ''heart''.');
end
rawPlotMaxHz = max(2, activeBandHz(2));
%% Load complex Low-IF baseband data
[I, Fs] = audioread(fileI);
[Q, FsQ] = audioread(fileQ);
if Fs ~= FsQ
    error('The I and Q recordings must have identical sample rates.');
end

I = I(:,1);
Q = Q(:,1);
numSamples = min(numel(I), numel(Q));
I = I(1:numSamples);
Q = Q(1:numSamples);

% Resample both channels to 48 kHz before phase/range processing.
% resample applies an anti-aliasing filter and preserves I/Q alignment.
targetFs = 48000;
if Fs ~= targetFs
    commonFs = gcd(Fs, targetFs);
    p = targetFs/commonFs;
    q = Fs/commonFs;
    I = resample(I, p, q);
    Q = resample(Q, p, q);
end
Fs = targetFs;
FsQ = targetFs;
z = I + I_Q_SIGN*1j*Q;
%z = z(1:end-10e6);
timeS = (0:numel(z)-1)' / Fs;

%% Completely unfiltered phase-derived range variation
% After the initial 48 kHz resampling, this branch has no additional
% low-pass, detrending, downsampling, or band-pass filtering. Compare with the
% lecture's unwrapped-phase FFT and inspect breathing harmonics.
phaseRawRad = unwrap(angle(z));
rangeRawM = phaseToRange * (phaseRawRad - phaseRawRad(1));

if lowpassHz >= Fs/2
    error('lowpassHz must be below the Nyquist frequency.');
end
% Use second-order sections rather than b/a coefficients. At a high WAV
% sample rate, the normalised 20 Hz cutoff is very small and direct-form
% Butterworth coefficients can become numerically ill-conditioned.
[zLP, pLP, kLP] = butter(4, lowpassHz/(Fs/2), 'low');
[sosLP, gLP] = zp2sos(zLP, pLP, kLP);
zFiltered = filtfilt(sosLP, gLP, z);
if any(~isfinite(zFiltered))
    error('The low-pass filter generated non-finite samples. Check that the recorded I/Q WAV files contain finite values.');
end

%% Phase to range variation
% angle() is restricted to [-pi, pi]; unwrap() removes false 2*pi jumps.
phaseRad = unwrap(angle(zFiltered));
rangeM = phaseToRange * (phaseRad - phaseRad(1)); %to get change in range

% Remove slow drift only for the rate spectra. Keep rangeM for the
% displacement plot because it is the measured range variation.
rangeForSpectrumM = detrend(rangeM, 1); %remove linear trend from slow movements

%% Downsample for convenient low-frequency analysis
decimation = max(1, floor(Fs/analysisFs)); %reduce sampling because not necessary so high, decimation is factor by which we reduce sampling rate
rangeSlowM = rangeForSpectrumM(1:decimation:end);
timeSlowS = timeS(1:decimation:end); %decimate spectrum and time
FsSlow = Fs/decimation;

if 2*activeBandHz(2) >= FsSlow
    error('The downsampled rate is too low for the selected analysis band.');
end

% Isolate the selected breathing or heart-rate band.
[zBand, pBand, kBand] = butter(4, activeBandHz/(FsSlow/2), 'bandpass');
[sosBand, gBand] = zp2sos(zBand, pBand, kBand);
vitalM = filtfilt(sosBand, gBand, rangeSlowM);
if any(~isfinite(vitalM))
    error('The selected-band filter generated non-finite samples.');
end

%% Range variation plots
%{
figure('Name', 'Task 3 - unfiltered phase-derived range');
plot(timeS, 1e3*rangeRawM, 'LineWidth', 1);
grid on;
xlabel('Time (s)');
ylabel('Range variation (mm)');
title('Unfiltered Low-IF CW range variation from unwrapped phase');
%}
figure('Name', 'Task 3 - phase-derived range');
plot(timeS, 1e3*rangeM, 'LineWidth', 1);
grid on;
xlabel('Time (s)');
ylabel('Range variation (mm)');
title('Low-IF CW range variation from unwrapped phase');

figure('Name', ['Task 3 - ' lower(modeLabel) ' component']);
plot(timeSlowS, 1e3*vitalM, 'LineWidth', 1);
grid on;
xlabel('Time (s)');
ylabel('Displacement (mm)');
title([modeLabel '-band range variation']);



%% FFTs: inspect the peaks
% The first spectrum uses the complete phase-derived range variation. The
% second uses the selected breathing or heart-rate band.
[rawSpectrum, rawFreqAxis] = singleSidedSpectrum(rangeRawM, Fs);
showBins = rawFreqAxis <= rawPlotMaxHz;
[rangeSpectrum, rangeFreqAxis] = singleSidedSpectrum(rangeM, Fs);
[vitalSpectrum, vitalFreqAxis] = singleSidedSpectrum(vitalM, FsSlow);
%{
figure('Name', 'Task 3 - unfiltered range spectrum');
plot(rawFreqAxis(showBins), rawSpectrum(showBins), 'LineWidth', 1.2);
grid on;
xlim([0 rawPlotMaxHz]);
xlabel('Frequency (Hz)');
ylabel('Normalised magnitude');
title('FFT of unfiltered phase-derived range variation (DC removed)');
%}
rawSpectrumDb = 20*log10(rawSpectrum + eps);
figure('Name', 'Task 3 - unfiltered range spectrum in dB');
plot(rawFreqAxis(showBins)*60, rawSpectrumDb(showBins), 'LineWidth', 1.2);
grid on;
xlim([0 rawPlotMaxHz*60]);
ylim([-80 0]);
xlabel('Frequency (per min)');
ylabel('Magnitude (dB, normalised)');
title('FFT of unfiltered phase-derived range variation');
%{
figure('Name', ['Task 3 - range and ' lower(modeLabel) ' spectra']);
tiledlayout(2,1);
nexttile;
plot(rangeFreqAxis, rangeSpectrum, 'LineWidth', 1.2);
grid on;
xlim([0 5]);
xlabel('Frequency (Hz)');
ylabel('Normalised magnitude');
title('FFT of complete phase-derived range variation (DC removed)');
nexttile;
plot(vitalFreqAxis, vitalSpectrum, 'LineWidth', 1.2);
grid on;
xlim([0 max(5, activeBandHz(2))]);
xlabel('Frequency (Hz)');
ylabel('Normalised magnitude');
title(['FFT of ' lower(modeLabel) '-band range variation']);
%}
% Logarithmic magnitude view: dB reveals weaker spectral peaks next to
% the dominant selected-band component. eps prevents log10(0).
%{
rangeSpectrumDb = 20*log10(rangeSpectrum + eps);
vitalSpectrumDb = 20*log10(vitalSpectrum + eps);
figure('Name', ['Task 3 - ' lower(modeLabel) ' spectra in dB']);
tiledlayout(2,1);
nexttile;
plot(rangeFreqAxis, rangeSpectrumDb, 'LineWidth', 1.2);
grid on;
xlim([0 5]);
ylim([-80 0]);
xlabel('Frequency (Hz)');
ylabel('Magnitude (dB, normalised)');
title('FFT of complete phase-derived range variation');
nexttile;
plot(vitalFreqAxis, vitalSpectrumDb, 'LineWidth', 1.2);
grid on;
xlim([0 max(5, activeBandHz(2))]);
ylim([-80 0]);
xlabel('Frequency (Hz)');
ylabel('Magnitude (dB, normalised)');
title(['FFT of ' lower(modeLabel) '-band range variation']);
%}
%{
% The same spectra on a per-minute axis for directly reading a rate.
figure('Name', ['Task 3 - ' lower(modeLabel) ' spectra per minute']);
tiledlayout(2,1);
nexttile;
plot(60*rangeFreqAxis, rangeSpectrum, 'LineWidth', 1.2);
grid on;
xlim([0 60*activeBandHz(2)]);
xlabel('Frequency (cycles/min)');
ylabel('Normalised magnitude');
title('FFT of complete phase-derived range variation (DC removed)');
nexttile;
plot(60*vitalFreqAxis, vitalSpectrum, 'LineWidth', 1.2);
grid on;
xlim([0 60*activeBandHz(2)]);
xlabel(['Frequency (' rateUnit '/min)']);
ylabel('Normalised magnitude');
title(['FFT of ' lower(modeLabel) '-band range variation']);
%}
function [spectrum, f] = singleSidedSpectrum(signal, Fs)
    % The mean is removed only to suppress the DC bin; no frequency band
    % is selected here. The Hann window reduces spectral leakage.
    signal = signal(:) - mean(signal);
    N = numel(signal);
    window = hann(N);
    Nfft = 2^nextpow2(N);
    X = fft(signal .* window, Nfft);
    f = (0:floor(Nfft/2))' * Fs/Nfft;
    spectrum = abs(X(1:floor(Nfft/2)+1));
    spectrum = spectrum / (max(spectrum) + eps);
end
