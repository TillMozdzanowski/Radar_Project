# Radar Project

Our KTH radar project explores radar signal processing in MATLAB and GNU Radio, from measuring target motion and range to synthetic aperture radar (SAR) imaging.

## Progress so far

- **CW radar:** Processed recordings of one and two targets to estimate velocity using Doppler spectra.
- **FMCW radar:** Developed range estimation, explored simultaneous range and velocity estimation, and implemented range-Doppler processing.
- **Real-time processing:** Added sound-card acquisition with a rolling buffer and live CW velocity or FMCW range plots.
- **SAR:** Implemented time-domain correlation and the Range Migration Algorithm (RMA) for simulated targets, and added RMA processing of recorded radar and synchronization signals.
- **Low-IF and stepped-frequency experiments:** Added signal-level comparisons, phase-based breathing and heart-motion analysis, and a single-sweep USRP burst acquisition setup.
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

### Review Meeting 6 — Low-IF analysis and stepped-frequency acquisition

`Review_6/` contains MATLAB processing for Doppler and phase-based motion measurements, a GNU Radio frequency-sweep setup, result figures, task notes, and supporting lecture/task PDFs.

- **Tasks 1–2 — Signal-level comparison:** `Code/Task1_2/Task12lowIF.m` processes paired WAV recordings for levels of 40, 50, 60, 70, 80, and 90 dB into a shared velocity-time spectrogram figure. At a 5.8 GHz carrier, it uses 0.1 s chunks, mean subtraction, Hann windows, fourfold FFT zero-padding, and per-frame magnitude normalization. The optional low-pass filter retains speeds up to 10 m/s. The current channel convention forms the complex signal from the `_im.wav` file plus `1j` times the `_re.wav` file.
- **Task 3 — Breathing and heart-rate analysis:** `Code/Task_3/task3_lowif_breathing_heart_rate.m` expects float I/Q WAV recordings taken after a Multiply Conjugate block. It resamples to 48 kHz, filters complex data at 20 Hz, unwraps phase, and converts phase change to range variation using `c/(4*pi*fc)` at 5.8 GHz. After detrending and reducing the analysis rate to 100 Hz, it isolates breathing (0.08–0.70 Hz) or heart motion (0.667–3.0 Hz). Displacement plots and normalized FFTs support inspection of spectral peaks; the current mode is `heart`, and `I_Q_SIGN` defaults to `-1`.
- **Figures and notes:** `Figures/` contains signal-level comparisons, breathing and heart-rate plots, and task 4 data/spectrum images. `Task_notes/1` records observations about transmit power, LO leakage, and TX/RX isolation.
- **Stepped-frequency acquisition:** `GNU/RM6.grc` defines the transmit/receive flowgraph; `GNU/RM6.py` is the runnable Python program generated with GNU Radio 3.10.12.0 and extended to launch the sweep controller. `GNU/RM6_epy_block_0.py` implements a thread-safe burst gate, and `GNU/sweep_controller_single.py` retunes the transmitter and receiver and triggers one burst per frequency. The transmitter multiplies a constant complex source by the gate; received samples feed a live waterfall and a binary file sink.

#### Default sweep configuration

| Variable | Default | Meaning |
| --- | --- | --- |
| `start_freq` | 5.4 GHz | First sweep frequency |
| `step_freq` | 2 MHz | Frequency increment |
| `num_steps` | 251 | Frequencies from 5.4 to 5.9 GHz inclusive |
| `samp_rate` | 1 MS/s | Transmit and receive sample rate |
| `samples_per_hop` | 50,000 | 50 ms of active transmit samples per hop |
| `tx_range` / `rx_range` | 80 / 40 | Initial UHD gain settings, adjustable in the GUI |

The flowgraph uses channel 0 with `TX/RX` for transmission and `RX2` for reception. Device addresses are empty, so configure explicit UHD device selection if the setup requires it. Both blocks initially tune to a hard-coded 5.4 GHz; update these settings too if changing the sweep start.

The controller performs one sweep. It waits 1 s initially, allows 0.1 s for the TX path to drain before each retune, and waits for LO settling (1 s at the first frequency, 0.05 s thereafter). It polls the burst gate until its samples have been produced. These delays are software timing: the flowgraph does not enforce TX/RX synchronization or guarantee phase coherence between hops. Sweep parameters are copied when the controller is constructed, so restart the program after changing them.

#### Running Review 6

For acquisition, use a Python 3 environment with GNU Radio/UHD, NumPy, PyQt5, and the Qt SIP bindings used by the generated program, plus a compatible USRP supporting the configured frequency range and sample rate. From the repository root:

```sh
cd Review_6/GNU
python3 RM6.py
```

Use `python` instead of `python3` where that is the configured GNU Radio interpreter. The sweep starts automatically, the GUI provides TX/RX gain controls and a baseband waterfall, and the terminal prints burst-completion messages. After the last hop, the GUI and receiver continue running; close the window or press Ctrl+C to stop acquisition. `sweep_controller_single.py` is imported by `RM6.py` and is not a standalone launcher.

The file sink writes `data.dat` in the working directory and overwrites it on each run. It records the continuous receive stream, including settling intervals and samples after the sweep, as headerless complex float32 I/Q samples (8 bytes per complex sample, about 8 MB/s at the default rate). The file contains no per-hop frequency labels or burst-boundary metadata. For example, read it in Python with `numpy.fromfile('data.dat', dtype=numpy.complex64)` on a system with matching byte order. The MATLAB WAV-processing scripts above require their own paired WAV recordings; they do not directly consume this binary sweep output.

To edit the flowgraph, open `GNU/RM6.grc` in GNU Radio Companion. Preserve or reapply the custom `SweepController` import and startup in `RM6.py` after regeneration: this startup code is not represented in the `.grc` file. Keep the controller module beside the generated program.

For MATLAB analysis, set the working directory to the relevant script folder and update `recordingFolder` or `fileI`/`fileQ` to your recordings. Current defaults reference external `RM6_recordings_big/NOPA/` and `RM6_recordings/` folders, which are not included in the repository. Select `measurementMode = 'breathing'` or `'heart'` in the task 3 script and verify the I/Q sign convention with known motion. Signal Processing Toolbox is required for the filtering, resampling, and window functions.

## Running the code

Open `.m` and `.mlx` files in MATLAB. The analysis scripts use Signal Processing Toolbox functions for windowing, filtering, and peak detection. Open `.grc` files in GNU Radio Companion; acquisition requires a compatible USRP and UHD support. The flowgraphs were generated with GNU Radio 3.10.12.0.

Recorded SAR scripts reference external files in `Recording_SAR/`, and RM5 analysis scripts reference WAV files in `Recordings_RM5/`. Update these input paths to match the local recording locations before running. Also check the WAV output paths and device settings in the GNU Radio flowgraphs. For signed velocity plots, verify the I/Q sign convention against a known target motion; the scripts document the alternative complex-signal convention.
