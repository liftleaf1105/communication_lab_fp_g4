# verify_py

numpy mirror of the offline chain (rx/, channel/, eval/) used to check the MATLAB logic without MATLAB.
`python3 t1.py` loopback/AWGN/CFO, `t2.py` trigger sensitivity, `t3.py` BER bracket, `t4.py` interference smoke test,
`t5.py` REC chain on emulated 3-copy captures, `python3 verify_py/mlint.py` (run from the repo root) block/bracket check of all .m files.
The QAM mapper is a Gray map of its own (BER-equivalent to MATLAB qammod, not bit-identical).
