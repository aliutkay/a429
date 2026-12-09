# arinc429_ip — Tasarım Dokümanı (IP 2.2.0)

ARINC 429 verici (TX), verici doğrulama (TX BIT + Word Checker) ve çok kanallı alıcı (RX0..RXn) IP'si.

- **Bus:** AXI4-Lite. Slave, **AXIL Studio** (`axilgen`, ZipCPU `easyaxil.v`) ile üretilir.
- **Çekirdek:** saf VHDL; **VHDL-93 ve VHDL-2008** ile derlenir. Üretici kütüphanesi veya primitive kullanılmaz.
- **Hedef:** üreticiden bağımsız. Öncelik Intel Quartus ve Microchip Libero; AMD Vivado ile de test edilir.

Register haritasının tek kaynağı [`a429/ipmap.py`](../../a429/ipmap.py). Bit düzeyindeki tam tablo
[`vhdl/axil/arinc429_axil_regs.md`](../axil/arinc429_axil_regs.md) dosyasındadır (otomatik üretilir).

---

## 1. Genel Mimari

```text
   AXI4-Lite paketli (SLAVE_AXI_REQ[110:0] / SLAVE_AXI_RSP[40:0]), tek saat: S_AXI_ACLK, S_AXI_ARESETN
                                        │
                   ┌────────────────────▼────────────────────┐
                   │ arinc429_axil_pk.v  (HDL Designer paket) │
                   │ arinc429_axil.v     (AXIL Studio slave)  │  94 register, 64 KB pencere
                   └────────────────────┬────────────────────┘
                          o_* / i_*     │   arinc429_ip.vhd (generator üretir) bağlar
                   ┌────────────────────▼────────────────────┐
                   │ arinc429_core.vhd                        │
                   │  a429_rst_sync ─► rst_n_sync (dağıtım FF)│
                   │  a429_timestamp (64-bit)                 │
                   │  a429_tx_channel ──────────────────────────► tx_high / tx_low / tx_slp
                   │     │ tx_word_start, tx_word_tx          │
                   │     ▼                                    │
                   │  a429_rx_channel  (TX BIT + Word Checker) ◄── txbit_rx_high / txbit_rx_low
                   │  a429_rx_channel × G_NUM_RX               ◄── rx_high[N-1:0] / rx_low[N-1:0]
                   └──────────────────────────────────────────┘
```

### Dosya yapısı

| Konum | Açıklama |
|---|---|
| `vhdl/rtl/arinc429_ip.vhd` | Üst modül. **`vhdl/scripts/gen_axil_spec.py` üretir, elle düzenlenmez** (§7). `arinc429_axil_pk` (Verilog) + `arinc429_core` (VHDL) |
| `vhdl/rtl/arinc429_core.vhd` | Bus'tan bağımsız çekirdek: reset senkronizörü, timestamp, TX, TX BIT, RX kanalları |
| `vhdl/rtl/a429_pkg.vhd` | Config record'ları (`t_rx_cfg`, `t_tx_cfg`), hata kodu sabitleri, kanal register record'ları |
| `vhdl/rtl/a429_presets_pkg.vhd` | HS / LS preset'lerinin **50 MHz varsayılanları** (generic varsayılanı ve birim testleri için) |
| `vhdl/rtl/a429_rst_sync.vhd` | Asenkron assert, senkron deassert, 2 FF reset senkronizörü (§6) |
| `vhdl/rtl/a429_timestamp.vhd` | 64-bit zaman damgası; `TS_LSB` okununca MSB atomik olarak latch'lenir |
| `vhdl/rtl/a429_sdp_ram.vhd` | Tek saatli simple dual-port RAM şablonu, `G_RAM_STYLE` (§8) |
| `vhdl/rtl/a429_cdc_sync.vhd` | `G_SYNC_STAGES` kademeli giriş senkronizörü |
| `vhdl/rtl/a429_glitch_filter.vhd` | Tek sembol (2-bit) süre koruyan glitch filtresi ve doyumlu sayaçlar |
| `vhdl/rtl/a429_rx_decoder.vhd` | Bit / Word çözücü, bit-31 null tahmini, 8 fiziksel hata bayrağı |
| `vhdl/rtl/a429_rx_core.vhd` | `cdc_sync` → `glitch_filter` → `rx_decoder` |
| `vhdl/rtl/a429_rx_cfg_sel.vhd` | RX HS / LS / Custom seçici (`CFG_APPLY` → 1 clk) |
| `vhdl/rtl/a429_rx_logger.vhd` | Dairesel RAM yazıcı, `FREEZE` / `DROP_CNT`, wrap bayrakları, hata kodu birleştirici |
| `vhdl/rtl/a429_word_checker.vhd` | TX BIT beklenen Word FIFO'su (`WORD_MISMATCH`, `NO_ECHO`, `UNEXPECTED_WORD`) |
| `vhdl/rtl/a429_rx_channel.vhd` | Alıcı kanalı: cfg_sel + rx_core + logger + 3 RAM + okuma işaretçileri (+ checker) |
| `vhdl/rtl/a429_tx_cfg_sel.vhd` | TX HS / LS / Custom seçici; meşgulken Word sınırında uygular |
| `vhdl/rtl/a429_tx_word_builder.vhd` | Label / SDI / Data / SSM + Odd / Even parity (kombinasyonel) |
| `vhdl/rtl/a429_tx_scheduler.vhd` | `INITIAL_DELAY` + `INTER_WORD_GAP` periyodik tetik; `SCHED_COUNT` = N ise N Word sonra durur |
| `vhdl/rtl/a429_tx_transmitter.vhd` | 32-bit RZ bipolar seri gönderici |
| `vhdl/rtl/a429_tx_core.vhd` | 3 alt blok + 3 MUX (§4) |
| `vhdl/rtl/a429_tx_word_evt.vhd` | `tx_busy` kenarlarından `word_start` / `word_done` |
| `vhdl/rtl/a429_tx_channel.vhd` | TX kanalı: cfg_sel + tx_core + word_evt + `TX_WORD_CNT` |
| `vhdl/axil/` | AXIL Studio çıktıları: `arinc429_axil.v`, `arinc429_axil_pk.v`, `.regspec.json`, `.axproj.json`, `arinc429_axil_regs.md`, `arinc429_axil_tb.v` |
| `vhdl/scripts/` | `gen_axil_spec.py` (generator), `run_tests.sh` (GHDL + Icarus), `run_formal.sh` (formal) |
| `vhdl/tb/` | 20 VHDL birim / entegrasyon testbench'i ve 2 Verilog top testbench'i |
| `vhdl/formal/` | 13 formal doğrulama sarmalayıcısı (SystemVerilog assert) |
| `tools/cosim/tb_cosim.v` | Python ↔ RTL eş-simülasyon testbench'i (`a429/cosim.py`) |
| `a429/presets.py` | HS / LS preset'lerinin saat frekansından hesaplanması (generator ve simülatör kullanır) |

---

## 2. Adres Haritası Özeti (64 KB pencere)

| Sayfa | Offset | İçerik |
|---|---|---|
| Global | `0x0000 – 0x0030` | `IP_ID`, `IP_VERSION`, `CAPS`, `CAPS_MEM`, `CLK_HZ`, `SOFT_RESET`, `GLOBAL_FREEZE`, `TS_CTRL`, `TS_LSB`, `TS_MSB` |
| TX | `0x0400 – 0x0484` | `TX_CTRL`, `TX_WORD`, `TX_SEND_CMD`, `TX_EXT_DATA`, `TX_EXT_LINE`, `TX_INITIAL_DELAY`, `TX_INTER_WORD_GAP`, `TX_SCHED_COUNT`, `TX_CFG`, `TX_CUST_*`, `TX_ACT_*`, `TX_STATUS`, `TX_WORD_CNT` |
| TX BIT (`TB_`) | `0x0800 – 0x09D0` | RX kanal sayfası + `TB_CHK_CTRL`, `TB_CHK_TIMEOUT`, `TB_CHK_OK_CNT`, `TB_CHK_ERR_CNT`, `TB_CHK_STATUS` |
| RX *n* (`RX{n}_`) | `0x4000 + n × 0x400` | `CTRL`, `STATUS`, `CFG`, `CUST_*`, `ACT_*`, sayaçlar, Word / Error / Bit RAM okuma portları |

- `CAPS` kanal sayısını ve TX / TX BIT / BITDIAG varlığını raporlar.
- `CAPS_MEM` RAM derinliklerini (log2) raporlar.
- `CLK_HZ` IP'nin üretildiği sistem saatini raporlar.

Yazılım bu üç register'ı okuyarak kendini yapılandırmaya uyarlar.

### RAM okuma (otomatik artan işaretçi)

- **Rastgele erişim:** `WORD_RADDR` / `ERR_RADDR` / `BIT_RADDR` yazılınca (`wr_strobe`) kanalın okuma işaretçisi o adrese
  yüklenir; RAM çıkışı 1 clk içinde hazırdır.
- **Blok okuma:** Kaydın son register'ı okununca (`WORD_RD_GAP_ERR`, `ERR_RD_DATA`, `BIT_RD_NULL`; `rd_strobe`) işaretçi
  dairesel olarak +1 ilerler. Bit işaretçisi `{word_idx, bit_idx}` olarak birlikte artar.
- Böylece başlangıç adresi bir kez yazılıp blok hiç ek `RADDR` yazmadan okunur. Kanal başına adres alanı 1 KB'tır.
- **Akış okuma (IP 2.2):** `WORD_STREAM` (+0x118), `ERR_STREAM` (+0x134), `BIT_STREAM` (+0x14C) her okunuşta kaydın
  sıradaki 32-bit parçasını verir; kaydın son parçası okununca işaretçi +1 ilerler. Parça sırası ve bit düzeni `RD_*`
  register'larıyla aynıdır:
  - Word: `TS_MSB`, `TS_LSB`, `DATA`, `GAP`, `GAP_ERR` (5 okuma / kayıt)
  - Error: `TS_MSB`, `TS_LSB`, `INFO` (`[31:16]` ADDR, `[15:0]` CODE), `DATA` (4 okuma / kayıt)
  - Bit: `PULSE`, `NULL` (`[31:16]` ERR, `[15:0]` DUR; 2 okuma / bit)

  `RADDR` bir kez yazılıp aynı adrese sabit adresli tek bir burst (hexbus `R<5N>`, artırmasız) atılarak N kayıt tek
  istekte okunur. `RADDR` yazımı, `CTRL.CLEAR`, kanal reseti ve eski usul son register okuması parça sayacını sıfırlar.
  İki akış okuması arasında en az 2 clk olmalıdır (hexbus AXI master'ı okumaları tek tek, en az 3 clk arayla yapar).

---

## 3. Veri Formatları ve Hata Kodları

**Word kaydı (144 bit):** `[143:80]` Word başı zaman damgası (clk) · `[79:48]` Word · `[47:16]` önceki gap süresi (clk,
bit 31'in tahmini bitişinden itibaren, §5) · `[15:0]` gap'teki glitch clk toplamı.

**Error kaydı (128 bit):** `[127:64]` zaman damgası · `[63:48]` hata kodu (bitmask) · `[47:32]` adres (bit no, 32 = gap,
FIFO indeksi) · `[31:0]` veri (süre, glitch clk sayısı veya Word).

**Bit Diagnostic kaydı (64 bit):** `[63:48]` pulse süresi · `[47:32]` pulse glitch clk · `[31:16]` null süresi · `[15:0]` null glitch clk.

| Bit | Kod | Kaynak | Açıklama |
|---|---|---|---|
| 0 | `BUS_FAULT` | decoder | Hat `11` |
| 1 | `NOISE_VIOLATION` | decoder | Fazdaki glitch clk toplamı limiti aştı |
| 2 | `GAP_VIOLATION` | decoder | Word'ler arası gap 4 bitten kısa |
| 3 | `BIT_EARLY` | decoder | Bit süresi `MIN_BIT`'ten kısa |
| 4 | `PULSE_GLITCH` | decoder | Pulse `MIN_PULSE`'tan kısa veya polarite değişti |
| 5 | `PULSE_STUCK` | decoder | Pulse `MAX_PULSE`'ı aştı |
| 6 | `BIT_TIMEOUT` | decoder | Bit `MAX_BIT` içinde bitmedi |
| 7 | `PARITY` | decoder | Parity hatası; Word geçerli sayılmaz, `data` = Word |
| 8 | `WORD_MISMATCH` | checker | Alınan Word gönderilenden farklı; `data` = beklenen |
| 9 | `NO_ECHO` | checker | Gönderilen Word `CHK_TIMEOUT` içinde alınmadı |
| 10 | `UNEXPECTED_WORD` | checker | FIFO boşken Word alındı |
| 11 | `LABEL_FILTERED` | — | Ayrılmış (Label filtresi bu sürümde yok, her zaman 0) |
| 12–15 | — | — | Ayrılmış |

Aynı clk'de birden fazla kaynak hata verirse kod bitleri **OR'lanır**, hiçbir hata kaybolmaz.
`addr` / `data` alanları öncelik sırasıyla alınır: önce decoder, sonra checker. Decoder clk başına en fazla bir hata bayrağı üretir.

---

## 4. TX Kanalı

`a429_tx_core` üç alt blok ve üç MUX içerir:

- **MUX 1 (`BUILDER_EN`):** Word kaynağı. Word Builder (Label / SDI / Data / SSM + parity) veya `TX_EXT_DATA`.
- **MUX 2 (`MSG_SCHED_EN`):** gönderim tetiği. Scheduler (`INITIAL_DELAY`, `INTER_WORD_GAP`, `SCHED_COUNT`) veya `TX_SEND_CMD` darbesi.
- **MUX 3 (`TRANSMITTER_EN`):** hattı süren. Word Transmitter veya `TX_EXT_LINE` override (`11` = HIGH-Z, line driver destekliyorsa).

`a429_tx_cfg_sel`, `CFG_APPLY` geldiğinde TX boştaysa config'i 1 clk'de uygular. TX meşgulse isteği bekletir ve Word bitince uygular;
Word ortasında config değişmez. `a429_tx_word_evt`, `tx_busy`'nin yükselen kenarında `word_start`, düşen kenarında `word_done` üretir.

**Clock hassasiyetinde zamanlama** (`tb_a429_timing` doğrular):

| Büyüklük | Hatta / ölçümde (clk) |
|---|---|
| TX pulse / null | tam `PULSE_DUR` / `NULL_DUR` |
| Word'ler arası NULL, sürekli `SEND_CMD` | `NULL_DUR + GAP_DUR` |
| Word'ler arası NULL, Scheduler | `NULL_DUR + GAP_DUR + INTER_WORD_GAP` |
| Scheduler periyodu | `32 × (PULSE_DUR + NULL_DUR) + GAP_DUR + INTER_WORD_GAP` |
| `INITIAL_DELAY` | ilk pulse tam `INITIAL_DELAY` clk gecikir |
| RX Bit Diagnostic pulse / null, Word gap | hattaki süreyle aynı (CDC + glitch filtresi her kenarı eşit geciktirir) |
| RX sınırları | `MIN/MAX_PULSE`, `MIN/MAX_BIT` ve `4 × MIN_BIT` gap tam değerde kabul, 1 clk dışında ret |

Gap'in son clk'i, yeni tetiğin örneklendiği `WT_IDLE` clk'idir. Bu yüzden `TX_STATUS.BUSY` Word sonunda `GAP_DUR − 1` clk sürer.

---

## 5. RX Kanalı

```text
pin ─► cdc_sync ─► glitch_filter ─► rx_decoder ─► rx_logger ─► Word RAM / Error RAM / Bit RAM ─► okuma işaretçileri
                        ▲               ▲   │                ▲
                        └── rx_cfg_sel ─┘   └─► word_checker ┘  (yalnızca TX BIT kanalı)
```

- **Gecikme:** pin → decoder sabit gecikmesi `G_SYNC_STAGES + glitch_size + 1` clk'tir. Tüm kenarlar eşit geciktiği için süreler korunur.
- **Glitch penceresi:** `glitch_win_cnt`, mevcut kararlı durumda hattın glitch'li kaldığı toplam clk sayısıdır; yeni kararlı durumda sıfırlanır.
  `PULSE_ERR` / `NULL_ERR` / `GAP_ERR` limitleri ve Word / Bit kayıtlarındaki glitch alanları bu yüzden clk cinsindendir.
- **Config:** decoder zaman / gürültü / parity değerlerini yalnızca Word almıyorken (`IDLE` / `ERR_RECOVERY`) kendi içine kopyalar;
  `CFG_APPLY` yarım Word'ü bozmaz.
- **Gap ölçümü:** bit 31'in null süresi hattan ayırt edilemez. Bu yüzden bit 31'in bitişi, bit 31 pulse + bit 30 null olarak tahmin edilir;
  gap bu noktadan sayılır.
- **Logger:** RAM'e yazma olayın (`word_valid`, `bit_valid`, hata) geldiği clk'de yapılır; arada yazma register'ı yoktur.
  - `CTRL.ENABLE` reset değeri **1**'dir (IP 2.2; önceki sürümlerde 0). `CTRL.ENABLE = 0` iken hiçbir kayıt yazılmaz ve sayaçlar artmaz. Decoder arka planda çalışmaya devam eder.
  - `FREEZE` veya `GLOBAL_FREEZE` aktifken kayıt yazılmaz, atılanlar `DROP_CNT` ile sayılır.
- **Word Checker (TX BIT):** TX'in gönderdiği her Word `tx_word_start` anında FIFO'ya girer. TX BIT alıcısından gelen her geçerli Word
  FIFO başıyla karşılaştırılır; hatalı alınan Word FIFO'dan düşülür. FIFO'nun veri dizileri reset almaz, geçerlilikleri `count` belirler.

---

## 6. Reset Yapısı

Dış arayüzde reset asenkron olabilir; içeride tek senkron reset kullanılır.

```text
S_AXI_ARESETN ─► arinc429_axil (senkron)
      └────────► a429_rst_sync ─ rst_n_async ──► tx_high / tx_low maskesi (saat olmasa da '00')
                 (asenkron assert,     └──► rst_n_sync (reset almayan dağıtım FF'i)
                  senkron deassert)          ├─► ts_rst_n = rst_n_sync AND NOT rst_all ─► a429_timestamp
                                             ├─► a429_tx_channel: ch_rst_n = rst_n AND NOT soft_rst ─► alt modüller
                                             └─► a429_rx_channel: ch_rst_n = rst_n AND NOT soft_rst ─► alt modüller
```

- `S_AXI_ARESETN`, AXI4 kuralına uygun olarak `S_AXI_ACLK`'ye senkron bırakılan sistem reset'idir; AXIL slave onu doğrudan kullanır.
- Asenkron reset yalnızca `a429_rst_sync` içindedir (2 FF). Diğer tüm modüller `process (clk)` içinde **tek bir senkron reset** kullanır.
  Reset sinyalleri bir FF çıkışından sürülür, kombinasyonel mantıktan değil.
- `SOFT_RESET` darbeleri kanal seviyesinde `ch_rst_n`'e birleşir ve bir clk sonra etki eder. Alt modüllerde `soft_rst` portu yoktur.
- Yalnızca kontrol register'ları (FSM durumu, işaretçiler, sayaçlar, valid bayrakları) resetlenir.
  Veri register'ları (FIFO dizileri, shift / gap latch'leri, gönderici Word latch'i, Word başı zaman damgası) reset almaz.
- `CLEAR` türü komutlar modül içinde kalır ve yalnızca ilgili register'ları sıfırlar:

| Sıfırlama | Kapsam |
|---|---|
| `S_AXI_ARESETN` | Her şey; TX hat çıkışları saat olmadan da `00` |
| `SOFT_RESET.RST_ALL` | Tüm kanallar ve timestamp |
| `SOFT_RESET.TX` / `TXBIT` / `RXn` | Yalnızca o kanal |
| `RXn_CTRL.CLEAR` | Logger sayaçları, wrap bayrakları, `LAST_WORD`, RAM okuma işaretçileri |
| `TB_CHK_CTRL.CLEAR` | Checker FIFO işaretçileri ve `FIFO_OVF` (OK / ERR sayaçları hariç) |
| `TS_CTRL.CLEAR` | Yalnızca 64-bit timestamp sayacı |
| scheduler `enable = 0` | Yalnızca scheduler FSM'i |

---

## 7. Yapılandırma ve Generator

Yapılandırma **yalnızca** üretilen `arinc429_ip.vhd` içine generic değerleri olarak gömülür. `vhdl/rtl` altındaki diğer dosyalar değişmez.
Register haritası (`CAPS`, `CAPS_MEM`, `CLK_HZ`, `RADDR` genişlikleri) aynı değerlerle birlikte üretilir.

```bash
python vhdl/scripts/gen_axil_spec.py --clk-hz 50000000 --word-depth 64 --err-depth 32 \
       --bitdiag-words 4 --ram-style auto --axil-studio ../axil-studio
```

| Seçenek | Varsayılan | Açıklama |
|---|---|---|
| `--num-rx N` | 1 | RX kanal sayısı (0–16) |
| `--no-tx`, `--no-txbit` | — | TX / TX BIT kanalını kapatır |
| `--clk-hz` | 50000000 | Sistem saati. HS / LS preset'leri bu değerden hesaplanır (`a429/presets.py`; desteklenen aralık yaklaşık 10–300 MHz) |
| `--word-depth`, `--err-depth` | 256 | Kanal başına Word / Error RAM derinliği (2'nin kuvveti, 2–65536) |
| `--bitdiag-words` | 8 | Bit Diagnostic RAM'deki Word sayısı (2'nin kuvveti, 2–256) |
| `--no-bitdiag` | — | Bit Diagnostic RAM'i kapatır (`CAPS.BITDIAG = 0`) |
| `--ram-style` | `auto` | Log RAM'lerinin stili (§8) |
| `--plain-top` | — | Paketli `SLAVE_AXI_REQ/RSP` yerine düz `S_AXI_*` portlu top |
| `--axil-studio <yol>` | — | AXIL Studio Verilog çıktılarını da üretir. **Kanal sayısı, derinlik veya BITDIAG değişince gereklidir** |
| `--library <yol>` | `arinc429.axlib.json` | AXIL Studio IP kütüphanesi (`''` = yazma) |

Preset'ler `arinc429_core` → kanal → `cfg_sel` zincirinde `G_*_PRESET_HS/LS` record generic'leriyle taşınır.
`a429_presets_pkg` yalnızca 50 MHz varsayılanlarını içerir; farklı bir saat için bu dosya değiştirilmez, top yeniden üretilir.

---

## 8. Üreticiden Bağımsız Kullanım

- **RAM:** `a429_sdp_ram`, tek saatli, senkron yazmalı, register'lı okumalı, reset ve byte-enable içermeyen standart çıkarım şablonudur.
  Tüm araçlar bu şablonu blok RAM, dağıtık RAM veya register olarak tanır. `G_RAM_STYLE` aynı değeri üç attribute'a birlikte yazar;
  her araç kendi attribute'unu okur, diğerlerini yok sayar:

  | Attribute | Araç | Örnek değerler |
  |---|---|---|
  | `ram_style` | AMD Vivado | `auto`, `block`, `distributed`, `registers` |
  | `ramstyle` | Intel Quartus | `M9K`, `M10K`, `M20K`, `MLAB`, `logic` |
  | `syn_ramstyle` | Synplify (Microchip Libero) | `lsram`, `uram`, `registers` |

- **Senkronizörler** (`a429_rst_sync`, `a429_cdc_sync`):
  - Vivado: `ASYNC_REG`
  - Quartus: `altera_attribute "-name SYNCHRONIZER_IDENTIFICATION FORCED"` ve `preserve`
  - Synplify / Libero: `syn_preserve`
- **Başlangıç değeri kullanılmaz.** Davranış yalnızca reset'e dayanır; kapalı checker / BITDIAG / TX yolları açıkça `'0'` sürülür.
  Bu, başlangıç değerini desteklemeyen araçlar (ör. Microchip flash aileleri, ASIC akışları) içindir. İstisna RAM içeriğinin
  simülasyon başlangıç değeridir; işlevsel olarak buna güvenilmez.
- **Kısıtlar** (HDL'de değil, araca özel kısıt dosyasında). Tek saat domain'i dışında yalnızca reset ve ARINC alıcı pinleri asenkrondur:

  ```tcl
  # Quartus / Libero (SDC) ve Vivado (XDC)
  create_clock -period 20.000 -name S_AXI_ACLK [get_ports S_AXI_ACLK]
  set_false_path -from [get_ports S_AXI_ARESETN]
  set_false_path -from [get_ports {rx_high* rx_low* txbit_rx_high txbit_rx_low}]
  ```

- **Karma dil:** AXIL slave Verilog, çekirdek VHDL'dir; hedef aracın karma dil desteği olmalıdır.
  GHDL eklentisi olmayan Yosys gibi tek dilli akışlarda AXIL'in VHDL karşılığı gerekir.

### Kaynak kullanımı (1 RX + TX + TX BIT, varsayılan derinlikler)

AMD Vivado 2025.2, xc7a100t-1, out-of-context, post-route:

| LUT | FF | BRAM36 | LUTRAM |
|---:|---:|---:|---:|
| 3319 | 3146 | 10 | 66 (checker FIFO) |

- DRC'de BRAM asenkron kontrol uyarısı (REQP-1839) yoktur; asenkron reset recovery ihlali yoktur.
- 50 MHz hedefinde zamanlama bol paylı geçer. 100 MHz'de en kötü yol decoder'ın bit-31 karşılaştırma zinciridir (WNS yaklaşık −2.4 ns).
- Quartus ve Libero sonuçları henüz ölçülmemiştir.

---

## 9. Doğrulama

| Komut | Kapsam |
|---|---|
| `bash vhdl/scripts/run_tests.sh` | 20 VHDL testbench'i **VHDL-93 ve VHDL-2008** ile (GHDL), AXIL testbench'i (Icarus, 416 kontrol), top entegrasyon ve TX→RX0 loopback (GHDL synth netlist + Icarus) |
| `bash vhdl/scripts/run_formal.sh` | 13 formal ispat (GHDL synth + Yosys SAT): 1 kombinasyonel, 6 k-indüksiyon, 6 BMC |
| `pytest tests/test_selftest.py` | Uygulamanın loopback test takımı gerçek RTL'e karşı (`a429/cosim.py`) |
| `pytest tests` | Uygulama birim testleri |

**Formal ispatlar:**

- **Kombinasyonel (tüm 2³² giriş):** `a429_tx_word_builder`.
- **k-indüksiyon:** `a429_tx_word_evt`, `a429_tx_scheduler`, `a429_timestamp`, `a429_rx_cfg_sel`, `a429_tx_cfg_sel`, `a429_rx_logger`.
  Logger için ispatlanan garantiler: FREEZE / ENABLE=0 / reset sırasında RAM'e yazılmaması, hata bitlerinin kaybolmaması, yazma adresinin sayaca eşit olması.
- **BMC:** `a429_glitch_filter`, `a429_tx_transmitter` (`11` üretmeme), `a429_tx_core`, `a429_rx_decoder`, `a429_word_checker`, `arinc429_axil`.

FIFO dizileri bellek olarak çıkarıldığı için akış, SAT'tan önce `memory_map` çalıştırır.

**Eş-simülasyon taşıması:** Python ile simülatör satır tabanlı bir protokolle konuşur (`W`, `R`, `T`, `M`, `Q`).
Linux / macOS'ta isimli FIFO, Windows'ta simülatörün stdin / stdout'u (`+STDIO`) kullanılır. Verilator varsa tercih edilir
(Icarus'tan yaklaşık 20 kat hızlı), yoksa Icarus kullanılır.

**Araçlar:**

- **Windows:**
  - Yosys ve Icarus: [OSS CAD Suite](https://github.com/YosysHQ/oss-cad-suite-build/releases)
  - GHDL: [ghdl/ghdl sürümleri](https://github.com/ghdl/ghdl/releases) (`ghdl-mcode-*-ucrt64.zip`); OSS CAD Suite'in Windows paketinde GHDL yoktur.
  - Betikler Git Bash ile çalışır.
- **Linux / WSL:** OSS CAD Suite Linux paketi GHDL, Icarus, Verilator ve Yosys'i birlikte içerir. Verilator için sistemde `g++` ve `make` gerekir.
