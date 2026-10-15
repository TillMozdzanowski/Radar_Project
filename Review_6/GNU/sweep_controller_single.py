import threading
import time


class SweepController(threading.Thread):

    def __init__(self, tb):

        super().__init__()

        self.tb = tb

        # Take frequencies from the flowgraph
        self.freqs = [
            self.tb.start_freq + i*self.tb.step_freq
            for i in range(self.tb.num_steps)
        ]

        #self.freqs = [
        #    5.40e9 + i*2e6
        #    for i in range(51)
        #]      

        #self.samples_per_step = 50000   # burst samples

        # Pull samples_per_step from the GNU Radio flowgraph variables
        self.samples_per_step = self.tb.samples_per_hop

        self.daemon = True

    def run(self):

        # Initial dead time
        #print("Initial 1 second delay")
        time.sleep(1)

        previous_freq = None

        for step, freq in enumerate(self.freqs):

            # Wait for previous burst to finish

            while self.tb.epy_block_0.is_busy():

                time.sleep(0.01)

            time.sleep(0.1)   # allow UHD TX path to drain, can be adjusted depending on the results

            self.tb.uhd_usrp_sink_0_0.set_center_freq(freq, 0)

            t0 = time.time()

            self.tb.uhd_usrp_source_0_0.set_center_freq(freq,0)

            # LO settling time

            if previous_freq is None:

                settle_time = 1.0

            else:

                settle_time = 0.05 # can be adjusted depending on the results

            time.sleep(settle_time)

            self.tb.epy_block_0.start_burst(
                self.samples_per_step
            )

            time.sleep(0.01)

            # Wait until burst has actually finished

            while self.tb.epy_block_0.is_busy():

                time.sleep(0.01)

            print("%.3f s  Burst %d/%d complete at %.6f GHz" % (
                time.time(), step + 1, len(self.freqs), freq / 1e9
            ))

            previous_freq = freq
