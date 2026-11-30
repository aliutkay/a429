# Otomatik üretilen sayısal değerler

Bu dosya `tools/elec_doc/gen_figures.py` tarafından uygulamanın hesap motorundan üretilir; elle düzenlemeyin.

## High Speed (100k) – 50 MHz, ±50 ppm, ε = %5, HI-8591 + LVCMOS33

| RX ara değer | MIN (Pmin) | NOM | MAX (Pmax) |
|---|---:|---:|---:|
| Bit Rate (kbps) | 100 | 100 | 100 |
| 1 Bit Time (µs) | 9.75 | 10 | 10.25 |
| ½ Bit Time (µs) | 4.75 | 5 | 5.25 |
| Rise Time (µs) | 1 | 1.5 | 2 |
| Fall Time (µs) | 1 | 1.5 | 2 |
| Receiver giriş genliği A (V) | 6.5 | — | 13 |
| Rising Edge eşik etkisi (µs) | -2.5 | -1.125 | -0.52885 |
| Falling Edge eşik etkisi (µs) | 0.48077 | 1.2563 | 2.0192 |
| FPGA giriş eşiği v = Vt / VCC (alt / NOM / üst) | 0.22039 | 0.42424 | 0.6734 |
| Rising Edge gecikmesi: Receiver giriş eşiği → FPGA (µs) | 1.0108 | 0.59858 | 0 |
| Falling Edge gecikmesi: Receiver giriş eşiği → FPGA (µs) | 0 | 0.60142 | 1.0175 |
| FPGA'da görülen Pulse süresi (µs) | 1.7199 | 5.1341 | 7.7579 |
| Receiver çıkışı Bit Time (µs) | 9.75 | 10 | 10.25 |
| Receiver çıkışı Null süresi (µs) | 1.9921 | 4.8659 | 8.5301 |

| RX süre (ε ve ppm dahil) | µs | clk |
|---|---:|---:|
| Min Pulse | 1.6339 | 81 |
| Max Pulse | 8.1458 | 408 |
| Min Bit | 9.2625 | 463 |
| Max Bit | 10.763 | 539 |
| Min Null | 1.8925 | 94 |
| Max Null | 8.9566 | 448 |
| Word Gap referans süresi (4 × Min Bit) | 37.04 | 1852 |
| Glitch Filter Size | 0.4 | 20 |
| Pulse Glitch referans süresi | 1.62 | 81 |
| Null Glitch referans süresi | 1.88 | 94 |

| TX değer | MIN | NOM | MAX |
|---|---:|---:|---:|
| ARINC 1 Bit Time limiti (µs) | 9.75 | 10 | 10.25 |
| ARINC ½ Bit Time limiti (µs) | 4.75 | 5 | 5.25 |
| FPGA 1 Bit Time (µs) | 9.9995 | 10 | 10.0005 |
| FPGA Pulse süresi (µs) | 4.99975 | 5 | 5.00025 |
| FPGA Null süresi (µs) | 4.99975 | 5 | 5.00025 |
| FPGA → Driver eşik kayması (µs) | -0.0015 | 0 | 0.0015 |
| Line Driver gecikme asimetrisi tPHL − tPLH (µs) | -0.15 | 0 | 0.15 |
| Line Driver Rise Time (%10–%90, µs) | 1 | 1.5 | 2 |
| Line Driver Fall Time (%10–%90, µs) | 1 | 1.5 | 2 |
| Hatta oluşan Pulse süresi (µs) | 4.84825 | 5 | 5.15175 |
| Hatta oluşan ½ Bit Time X (ARINC 429 Standart, µs) | 4.84825 | 5 | 5.15175 |
| Hatta oluşan Null süresi (µs) | 4.84775 | 5 | 5.15225 |
| Hatta oluşan 1 Bit Time (µs) | 9.9995 | 10 | 10.0005 |
| Pulse tepesinde düz bölge (µs) | 2.34825 | 3.125 | 3.90175 |
| Null fazında düz bölge (µs) | 2.34775 | 3.125 | 3.90225 |
| Word Gap süresi (µs) | 39.998 | 40 | 40.002 |
| Line Driver diferansiyel genliği Vdiff (V) | 9 | 10 | 11 |
| Gerçek Bit Rate (kbps) | 99.995 | 100 | 100.005 |

TX clock: Pulse = 250, Null = 250, Bit = 500, Gap = 2000 clk

## Low Speed (12.5k) – 50 MHz, ±50 ppm, ε = %5, HI-8591 + LVCMOS33

| RX ara değer | MIN (Pmin) | NOM | MAX (Pmax) |
|---|---:|---:|---:|
| Bit Rate (kbps) | 12.5 | 12.5 | 12.5 |
| 1 Bit Time (µs) | 78 | 80 | 82 |
| ½ Bit Time (µs) | 38 | 40 | 42 |
| Rise Time (µs) | 5 | 10 | 15 |
| Fall Time (µs) | 5 | 10 | 15 |
| Receiver giriş genliği A (V) | 6.5 | — | 13 |
| Rising Edge eşik etkisi (µs) | -18.75 | -7.5 | -2.6442 |
| Falling Edge eşik etkisi (µs) | 2.4038 | 8.375 | 15.144 |
| FPGA giriş eşiği v = Vt / VCC (alt / NOM / üst) | 0.22039 | 0.42424 | 0.6734 |
| Rising Edge gecikmesi: Receiver giriş eşiği → FPGA (µs) | 1.0108 | 0.59858 | 0 |
| Falling Edge gecikmesi: Receiver giriş eşiği → FPGA (µs) | 0 | 0.60142 | 1.0175 |
| FPGA'da görülen Pulse süresi (µs) | 20.643 | 40.878 | 55.517 |
| Receiver çıkışı Bit Time (µs) | 78 | 80 | 82 |
| Receiver çıkışı Null süresi (µs) | 22.483 | 39.122 | 61.357 |

| RX süre (ε ve ppm dahil) | µs | clk |
|---|---:|---:|
| Min Pulse | 19.611 | 980 |
| Max Pulse | 58.293 | 2915 |
| Min Bit | 74.1 | 3704 |
| Max Bit | 86.1 | 4306 |
| Min Null | 21.358 | 1067 |
| Max Null | 64.425 | 3222 |
| Word Gap referans süresi (4 × Min Bit) | 296.32 | 14816 |
| Glitch Filter Size | 4.9 | 245 |
| Pulse Glitch referans süresi | 19.6 | 980 |
| Null Glitch referans süresi | 21.34 | 1067 |

| TX değer | MIN | NOM | MAX |
|---|---:|---:|---:|
| ARINC 1 Bit Time limiti (µs) | 78 | 80 | 82 |
| ARINC ½ Bit Time limiti (µs) | 38 | 40 | 42 |
| FPGA 1 Bit Time (µs) | 79.996 | 80 | 80.004 |
| FPGA Pulse süresi (µs) | 39.998 | 40 | 40.002 |
| FPGA Null süresi (µs) | 39.998 | 40 | 40.002 |
| FPGA → Driver eşik kayması (µs) | -0.0015 | 0 | 0.0015 |
| Line Driver gecikme asimetrisi tPHL − tPLH (µs) | -0.15 | 0 | 0.15 |
| Line Driver Rise Time (%10–%90, µs) | 5 | 10 | 15 |
| Line Driver Fall Time (%10–%90, µs) | 5 | 10 | 15 |
| Hatta oluşan Pulse süresi (µs) | 39.8465 | 40 | 40.1535 |
| Hatta oluşan ½ Bit Time X (ARINC 429 Standart, µs) | 39.8465 | 40 | 40.1535 |
| Hatta oluşan Null süresi (µs) | 39.8425 | 40 | 40.1575 |
| Hatta oluşan 1 Bit Time (µs) | 79.996 | 80 | 80.004 |
| Pulse tepesinde düz bölge (µs) | 21.0965 | 27.5 | 33.9035 |
| Null fazında düz bölge (µs) | 21.0925 | 27.5 | 33.9075 |
| Word Gap süresi (µs) | 319.984 | 320 | 320.016 |
| Line Driver diferansiyel genliği Vdiff (V) | 9 | 10 | 11 |
| Gerçek Bit Rate (kbps) | 12.4994 | 12.5 | 12.5006 |

TX clock: Pulse = 2000, Null = 2000, Bit = 4000, Gap = 16000 clk

## Low Speed (12-14.5k) – 50 MHz, ±50 ppm, ε = %5, HI-8591 + LVCMOS33

| RX ara değer | MIN (Pmin) | NOM | MAX (Pmax) |
|---|---:|---:|---:|
| Bit Rate (kbps) | 12 | 12.5 | 14.5 |
| 1 Bit Time (µs) | 67.241 | 80 | 85.417 |
| ½ Bit Time (µs) | 32.759 | 40 | 43.75 |
| Rise Time (µs) | 5 | 10 | 15 |
| Fall Time (µs) | 5 | 10 | 15 |
| Receiver giriş genliği A (V) | 6.5 | — | 13 |
| Rising Edge eşik etkisi (µs) | -18.75 | -7.5 | -2.6442 |
| Falling Edge eşik etkisi (µs) | 2.4038 | 8.375 | 15.144 |
| FPGA giriş eşiği v = Vt / VCC (alt / NOM / üst) | 0.22039 | 0.42424 | 0.6734 |
| Rising Edge gecikmesi: Receiver giriş eşiği → FPGA (µs) | 1.0108 | 0.59858 | 0 |
| Falling Edge gecikmesi: Receiver giriş eşiği → FPGA (µs) | 0 | 0.60142 | 1.0175 |
| FPGA'da görülen Pulse süresi (µs) | 15.402 | 40.878 | 57.267 |
| Receiver çıkışı Bit Time (µs) | 67.241 | 80 | 85.417 |
| Receiver çıkışı Null süresi (µs) | 9.9739 | 39.122 | 70.015 |

| RX süre (ε ve ppm dahil) | µs | clk |
|---|---:|---:|
| Min Pulse | 14.632 | 731 |
| Max Pulse | 60.131 | 3007 |
| Min Bit | 63.879 | 3193 |
| Max Bit | 89.688 | 4485 |
| Min Null | 9.4752 | 473 |
| Max Null | 73.516 | 3676 |
| Word Gap referans süresi (4 × Min Bit) | 255.44 | 12772 |
| Glitch Filter Size | 3.64 | 182 |
| Pulse Glitch referans süresi | 14.62 | 731 |
| Null Glitch referans süresi | 9.46 | 473 |

| TX değer | MIN | NOM | MAX |
|---|---:|---:|---:|
| ARINC 1 Bit Time limiti (µs) | 78 | 80 | 82 |
| ARINC ½ Bit Time limiti (µs) | 38 | 40 | 42 |
| FPGA 1 Bit Time (µs) | 79.996 | 80 | 80.004 |
| FPGA Pulse süresi (µs) | 39.998 | 40 | 40.002 |
| FPGA Null süresi (µs) | 39.998 | 40 | 40.002 |
| FPGA → Driver eşik kayması (µs) | -0.0015 | 0 | 0.0015 |
| Line Driver gecikme asimetrisi tPHL − tPLH (µs) | -0.15 | 0 | 0.15 |
| Line Driver Rise Time (%10–%90, µs) | 5 | 10 | 15 |
| Line Driver Fall Time (%10–%90, µs) | 5 | 10 | 15 |
| Hatta oluşan Pulse süresi (µs) | 39.8465 | 40 | 40.1535 |
| Hatta oluşan ½ Bit Time X (ARINC 429 Standart, µs) | 39.8465 | 40 | 40.1535 |
| Hatta oluşan Null süresi (µs) | 39.8425 | 40 | 40.1575 |
| Hatta oluşan 1 Bit Time (µs) | 79.996 | 80 | 80.004 |
| Pulse tepesinde düz bölge (µs) | 21.0965 | 27.5 | 33.9035 |
| Null fazında düz bölge (µs) | 21.0925 | 27.5 | 33.9075 |
| Word Gap süresi (µs) | 319.984 | 320 | 320.016 |
| Line Driver diferansiyel genliği Vdiff (V) | 9 | 10 | 11 |
| Gerçek Bit Rate (kbps) | 12.4994 | 12.5 | 12.5006 |

TX clock: Pulse = 2000, Null = 2000, Bit = 4000, Gap = 16000 clk

