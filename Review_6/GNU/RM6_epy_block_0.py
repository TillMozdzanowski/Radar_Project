"""
Embedded Python Block - Burst Gate
Outputs 1+0j when enabled, otherwise 0+0j.
"""

import numpy as np
from gnuradio import gr
import threading


class blk(gr.sync_block):

    def __init__(self):

        gr.sync_block.__init__(
            self,
            name="Burst Gate",
            in_sig=None,
            out_sig=[np.complex64]
        )

        self.lock = threading.Lock()

        self.samples_remaining = 0


    # Called externally to start a burst
    def start_burst(self, number_of_samples):

        with self.lock:
            self.samples_remaining = int(number_of_samples)

    def is_busy(self):

        with self.lock:
            return self.samples_remaining > 0

    def samples_left(self):
        with self.lock:
            return self.samples_remaining

    def work(self, input_items, output_items):

        out = output_items[0]

        with self.lock:
            remaining = self.samples_remaining

            if remaining > 0:

                n = min(len(out), remaining)

                out[:n] = 1.0 + 0.0j

                if n < len(out):
                    out[n:] = 0.0 + 0.0j

                self.samples_remaining -= n

            else:

                out[:] = 0.0 + 0.0j


        return len(out)