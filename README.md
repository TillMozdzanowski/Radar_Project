# Radar Project

Our KTH radar project explores radar signal processing in MATLAB and GNU Radio, from measuring target motion and range to synthetic aperture radar (SAR) imaging.

## Progress so far

- **CW radar:** Processed recordings of one and two targets to estimate velocity using Doppler spectra.
- **FMCW radar:** Developed range estimation, explored simultaneous range and velocity estimation, and implemented range-Doppler processing.
- **Real-time processing:** Added sound-card acquisition with a rolling buffer and live CW velocity or FMCW range plots.
- **SAR:** Implemented time-domain correlation and the Range Migration Algorithm (RMA) for simulated targets, and added RMA processing of recorded radar and synchronization signals.
- **GNU Radio and I/Q Doppler processing:** Added USRP acquisition flowgraphs, single- and multiple-target velocity analysis, and signed velocity estimation from complex I/Q recordings.

## Repository contents

### Review Meeting 3 — CW and FMCW radar

`Review_3/` contains the CW, FMCW, range-Doppler, and real-time code, recordings, and result plots.

### Review Meeting 4 — SAR imaging

`Review_4/` contains simulated SAR experiments, processing scripts for real measurements, result figures, presentations, and supporting lecture material.

- **Task 1 — Time-domain correlation:** `Code - time correlation/` contains the MATLAB live script `RM4_1_Time_Correlation_v1.mlx` and the target simulation function `SAR_Data_Generation.m`. The experiments investigate increased sampling frequency, a longer rail aperture, targets at greater range, and higher radar frequencies. Task outputs are in `Task_1/` and `Figures_T1/`.
- **Task 2 — Range Migration Algorithm:** `Code - RMA/RM4_2_RMA_v1.mlx` implements simulated SAR imaging using an along-track FFT, Stolt interpolation, and inverse Fourier transforms. The experiments repeat the sampling-frequency, rail-length, target-range, and radar-frequency variations to compare image resolution and computation time with time-domain correlation. Outputs are in `Task_2/` and `Figures_T2/`.
- **Task 3 — Recorded SAR processing:** `Code - RMA/` contains `runSAR_task3.m`, `RM4_3_RMA_real_targets_recovered.m`, and `RM4_3_RMA_real_targets_version_tobias.m`. These scripts read radar-backscatter and synchronization channels, identify rail positions and upchirps, and prepare the data for imaging. The RMA implementations include chirp integration, windowing, cross-range padding, k-space resampling, and image reconstruction. `Figures_T3/` contains raw-signal, phase, FFT, Stolt-interpolation, and final-image plots.
- **Task 4 — SAR image results:** `Figures_T4/` contains image comparisons for 11 and 45 rail positions and a final SAR image.
- **Supporting material:** `plots_from_canvas/` contains reference images; `Radar_RM4.pptx` and `Presentation_Output/` contain presentation material; `important lecture material/` contains the task description and radar lectures.

The simulated experiments illustrate how a longer aperture and higher carrier frequency improve cross-range resolution, while targets farther from the rail have poorer cross-range resolution. The presentation also compares the computation times of time-domain correlation and RMA.

### Review Meeting 5 — GNU Radio acquisition and velocity estimation

`Review_5/` contains GNU Radio Companion flowgraphs, generated Python programs, MATLAB analysis scripts, figures for tasks 1–4, and lecture/task PDFs.

- **Acquisition:** `RM5_Task1/` contains `RM5_Task1.grc`, its generated Python program, the alternative `gnutest.py` setup, and `RM5_Task1a.mlx`. `RM5_Task2/` contains `RM5_T2.grc` and its generated Python program. The flowgraphs use USRP transmit/receive blocks at 5.8 GHz and save received data to WAV files. The task 2 flowgraph records real and imaginary components separately.
- **Task 1 — Real-channel Doppler analysis:** `Code/Task 1/task1A.m` and `task1B.m` estimate the speed of one or two dominant scatterers from the real component of task 1 recordings.
- **Task 2 — Real-channel analysis of task 2 recordings:** `Code/Task 2/task2A.m` and `task2B.m` apply the corresponding single- and multiple-target processing to task 2 recordings.
- **Task 3 — Signed I/Q Doppler analysis:** `Code/Task 3/task3A.m` and `task3B.m` combine the real and imaginary task 1 recordings into a complex signal and use a centered FFT to estimate signed velocities for one or two dominant scatterers.
- **Task 4 — Signed analysis of task 2 recordings:** `Code/Task 4/task4A.m` and `task4B.m` apply complex I/Q processing to task 2 recordings, retaining positive and negative Doppler frequencies.
- **Processing and outputs:** The MATLAB scripts use per-chunk mean subtraction, Hann windows, fourfold FFT zero-padding, Doppler-to-velocity conversion, and per-time-frame normalization. They include optional velocity filtering, peak selection, and moving-average velocity traces. `Figures/` contains captured-data plots, velocity-time spectrograms, strongest-scatterer traces for tasks 1a–4b, and `GnuRadioSetup.png`.
- **Supporting material:** `important lecture material and Tasks/` contains the task description and lectures on radar configurations, clutter, signal processing, and project work.

## Running the code

Open `.m` and `.mlx` files in MATLAB. The analysis scripts use Signal Processing Toolbox functions for windowing, filtering, and peak detection. Open `.grc` files in GNU Radio Companion; acquisition requires a compatible USRP and UHD support. The flowgraphs were generated with GNU Radio 3.10.12.0.

Recorded SAR scripts reference external files in `Recording_SAR/`, and RM5 analysis scripts reference WAV files in `Recordings_RM5/`. Update these input paths to match the local recording locations before running. Also check the WAV output paths and device settings in the GNU Radio flowgraphs. For signed velocity plots, verify the I/Q sign convention against a known target motion; the scripts document the alternative complex-signal convention.
