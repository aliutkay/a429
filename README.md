# ARINC 429 Test Aracı (AXIL Studio IP Arayüzü · PySide6/Qt)

[AXIL Studio](https://github.com/aliutkay/axil-studio) **UART-to-AXI Debug Bridge** üzerinden çalışan
ARINC 429 IP test ve analiz uygulaması. Config hesaplama, IP register yazma/okuma, Word / Bit Diagnostic /
Error çözümleme, dalga formu grafikleri, TX canlı kontrol ve proje dosyaları tek arayüzdedir.

Seri port bağlantısı ve register erişimi tamamen **AXIL Studio Debug Bridge** üzerinden yapılır; uygulama
kendi seri portunu açmaz. Studio olmadan açıldığında **çevrimdışı modda** (Config hesabı ve kayıtlı
okumaları inceleme) çalışır.

## Kurulum

1. AXIL Studio'nun çalıştığı Python ortamına `matplotlib` kurun (`PySide6` AXIL Studio ile zaten kuruludur):
   ```bash
   pip install -r requirements.txt
   ```
2. **IP paketi (önerilen):** AXIL Studio → **IP Library** → *IP paketi aç…* → bu reponun klasörünü seçin.
   Repo bir AXIL Studio IP paketidir (`axil-ip.json`): kütüphane `arinc429.axlib.json`, HDL `vhdl/rtl`,
   arayüz kök klasördeki `axil-interface.json`, belgeler `docs/` ve `vhdl/doc/` (IP Library → *Belgeler*).
   Yalnızca kütüphane dosyasını *Kütüphane aç…* ile açmak da olur.
   Kütüphanede `ARINC429` IP'si (sürüm `2.2.0`, 100 register,
   *IP arayüzü* `arinc429`, HDL Generator için tam `regspec` ve `sources` ile vhdl/rtl dosyaları) bulunur; *Projeye al* / *Adres haritasına ekle* ile
   projeye yerleştirin. Kütüphane `axil-interface.json` ile aynı klasörde olduğundan Debug Bridge arayüzü
   ek ayar olmadan bulur.
   - Alternatif: Debug Bridge → *Debug* menüsü → *IP arayüzü klasörleri…* bölümüne bu reponun klasörünü
     ekleyin ve Register Map Editor'da IP'nin *IP arayüzü* (`panel`) alanına `arinc429` yazın.
   - Kütüphane, register haritasıyla birlikte `python3 vhdl/scripts/gen_axil_spec.py` ile yeniden üretilir
     (`--library` ile yol değiştirilebilir).
3. Debug Bridge'de IP seçilince **ARINC 429 arayüzü** düğmesi görünür.

### Bağımsız / Simülatör çalıştırma

- Çevrimdışı mod (yalnızca hesap ve kayıtlı okumalar):
  ```bash
  python main.py
  ```
- Dahili IP simülatörüyle deneme (donanım ve Studio olmadan):
  ```bash
  python main.py --sim
  ```
- Gerçek RTL eş-simülasyonuyla (TX → RX0 loopback; `ghdl` + `verilator` ya da `iverilog` gerekli;
  Linux / macOS ve Windows'ta çalışır, araç kurulumu: [`vhdl/doc/DESIGN.md` §9](vhdl/doc/DESIGN.md#9-doğrulama)):
  ```bash
  python main.py --cosim
  ```

## Sekmeler

| Sekme | İçerik |
|---|---|
| **Config** | Sol panelde **Genel** (System Clock, ±ppm), **RX Config** (ARINC 429 profili, Receiver entegresi, FPGA giriş standardı, Glitch Filter ve limitler, test toleransı, örnek dalga formu / tek bit grafikleri) ve **TX Config** (ARINC 429 profili). Sağda **RX / TX** alt sekmeleri: kontroller, ara hesaplar (çift tık → formül), hesaplanan register değerleri, panoya kopyalama ve **Debug Bridge config listesine ekle**. |
| **Kontrol** | Okunacak RX verileri (Word / Error / Bit Diagnostic: Tümü / Son N / Okunmasın), okuma ve yazma dosyası ayarları, IP/kanal harita durumu; sağda **RX İşlemleri** (**RX Config gönder**, **RX verilerini oku**, **Config + oku**), **TX İşlemleri** (**TX Config gönder**, **TX Canlı Kontrol…**), **IP Kontrol** (**IP reset**, **Durdur**), ilerleme çubuğu ve **İşlem Logu**. |
| **RX Okunan Veriler** | Word Listesi, Word Dalga Formu, Bit Diagnostic, Error Listesi, İstatistik ve tutarlılık kontrolleri. PASS/FAIL hücre renklendirmesi (neden için üzerine gelin veya sağ tıklayın). Word satırına çift tık → dalga formu. |
| **Test** | **Loopback Testi** (TX → RX), **Dış Doğrulama Modu (Ballard BusBox / OmniBusBox)** ve **Otonom Periyodik Test (AXIL Studio PCS)** (aşağıda **Test menüsü**). |
| **RX Hat Yakalama** | AXIL Studio `cmd_seq` (PCS) bloğunu FPGA tarafı tampon olarak kullanıp seçili kanalların (en fazla 4) RX **HIGH / LOW** hatlarını TIMER zaman damgasıyla kaydeder; ayrı **Waveform** panelinde canlı izlenir (aşağıda **RX Hat Yakalama**). |
| **TX Gönderilen Veriler** | TX Canlı Kontrol gönderim geçmişi (filtreleme, CSV dışa aktarma, projeyle kayıt) ve **TX Built-In Test (TX BIT · Wraparound Checker)** canlı sayaçları (`TX_WORD_CNT`, `TB_WORD_CNT`, `CHK_OK_CNT`, `CHK_ERR_CNT`, FIFO), Checker kontrolü ve tek tıkla `TB_` okuması. |

Üst başlık çubuğundan hedef kanal (`RX0`…`RXn`, `TX BIT`) seçilir.

## Test menüsü

**Test** sekmesinde üç otomatik test modu bulunur:

1. **Loopback Testi (TX → RX):** Kartın ARINC **TX** çıkışını dışarıdan test edilecek **RX** girişlerine bağlayın
   ve bu RX'leri işaretleyin; **TX BIT** kanalı TX hattını kart üzerindeki kendi alıcısıyla dinler ve Word Checker
   yankıyı karşılaştırır. IP ve hat entegrelerini birlikte doğrular.
2. **Dış Doğrulama Modu (Ballard BusBox / OmniBusBox):** Windows 64-bit Ballard BTIDriver DLL'leri
   (`BTICARD64.DLL` / `BTI42964.DLL`, `ctypes`) üzerinden BB1120 / OmniBusBox / UA2000 gibi harici bir referans
   cihazla **Kart TX + sürücü entegresini** (`Kart TX → Ballard RX`) ve **alıcı entegresi + Kart RX'i**
   (`Ballard TX → Kart RX`) birbirinden bağımsız test eder. Loopback'in gizleyebileceği FPGA saat / PLL kaymasını
   (Ballard 1 µs donanım timestamp'iyle), ARINC 429 bit/label sırasını, arıza yönünü (TX mi RX mi?) ve alıcı
   entegresinin gerçek gecikme asimetrisini ayrı ayrı raporlar.
3. **Otonom Periyodik Test (AXIL Studio PCS):** IP 2.1.0 loopback testlerinin tamamını (15 test: IP kimliği,
   hat boşta/polarite, HS/LS tek Word + Word Builder, HS/LS veri bütünlüğü + `xorshift32`, HS/LS `TX_SCHED_COUNT`
   burst, HS↔LS geçişi, parity hatası, hız uyuşmazlığı, 2-bit gap ihlali, 32-bit Bit Diagnostic zamanlama/gürültü
   ve logger `ENABLE`/`FREEZE`/`GLOBAL_FREEZE`) tek bir `cmd_seq` v2.0 bloğunun 512 komutluk I-mem'ine (510 komut)
   bir kez yükler ve FPGA içinde periyodik koşturur. PC'den ARINC 429 IP'ye test komutu gönderilmez; **Oku / Bağlan**
   veya 1 s otomatik okuma ile yalnızca PCS D-mem sayaçları okunur.

### Loopback testleri

| Test | Ne doğrular |
|---|---|
| Bağlantı ve IP kimliği, Hazırlık | `IP_ID`, sürüm, `CAPS`, `CLK_HZ`; `SOFT_RESET`, logger'lar açık + sayaçlar sıfır, checker |
| Hat boşta seviyesi | Boşta tüm alıcılar `00` (ters / pull-up'lı alıcı `11` olarak yakalanır) |
| Hat polaritesi | TX override HIGH / LOW / NULL → her alıcıda `10` / `01` / `00`: **A/B ters bağlantı**, kopuk kablo, ters alıcı çıkışı; HIGH-Z davranışı (bilgi) |
| Tek Word *(HS / LS)* | Word Builder (Label/SDI/Data/SSM + IP parity) → TX, TB, RX sayaçları, `LAST_WORD`, Checker |
| Veri bütünlüğü deseni *(HS / LS)* | 0x00.., 0x7F.., 0x55.., 0x2A.., walking-1 Word'leri; Word RAM sırası ve içeriği birebir |
| Bit zamanlaması *(HS / LS)* | Bit Diagnostic: hattaki pulse / null / bit süreleri RX kabul aralığında mı; TX'e göre pulse farkı (sürücü + alıcı gecikme asimetrisi), gürültü (glitch clk) |
| Scheduler periyodu ve gap ölçümü *(HS / LS)* | Timestamp farkları = 32 bit + gap + inter-word gap; RX'in ölçtüğü gap |
| Art arda gönderim *(HS / LS)* | Minimum gap (4 bit) ile kesintisiz akış: kayıpsız, hatasız, Checker FIFO taşmadan |
| HS ↔ LS art arda geçiş | 3 tur hız değişimi, her turda alım |
| Hız uyuşmazlığı tespiti | TX HS / RX LS ve TX LS / RX HS: Word kabul edilmez, `Pulse Glitch` / `Pulse Stuck` raporlanır |
| Parity hatası tespiti | Even parity'li Word reddedilir, `Parity Error` + hatalı Word Error RAM'de |
| Gap ihlali tespiti | 2 bit gap ile art arda Word → `Gap Violation`, standart gap'e dönünce alım devam |
| Logger kontrolleri | `ENABLE=0` (kayıt yok), `FREEZE` / `GLOBAL_FREEZE` (`DROP_CNT`) |
| Custom config | Config sekmesinde hesaplanan Custom TX / RX config ile desen + bit zamanlaması |

### Dış Doğrulama testleri (Ballard BusBox / OmniBusBox)

| Test | Ne doğrular |
|---|---|
| Bağlantı, IP kimliği ve Ballard öz-testi | `IP_ID`/`CAPS`/`CLK_HZ`, Ballard kart/core/kanal doğrulaması ve `BTICard_CardTest` (seviye 0..2) |
| Kart TX → BusBox RX *(HS / LS)* | Tek Word + bit/label sırası, veri bütünlüğü deseni, **bağımsız saat ve periyot ölçümü (ppm)**, 4-bit gap burst, parity hatası üretimi, HS ↔ LS geçişi (sürücü SLP) |
| BusBox TX → Kart RX *(HS / LS)* | Tek Word + bit/label sırası, veri bütünlüğü deseni, **alıcı entegre bit zamanlaması (referans 5 / 40 µs'ye göre asimetri)**, burst, parity hatası enjeksiyonu, hız uyuşmazlığı, HS ↔ LS geçişi |
| Çift yönlü stres *(HS / LS)* | Eşzamanlı Kart TX → BusBox RX ve BusBox TX → Kart RX tam çift yönlü doğrulama |
| Custom config | Config sekmesindeki HS/LS uyumlu Custom TX/RX ayarlarının Ballard referansıyla doğrulanması |

### Otonom Periyodik PCS testleri (AXIL Studio `cmd_seq` · IP 2.1.0)

- **Tek sequencer, 15 test (510 / 512 komut):** `address_map()` ile bağlı ARINC 429 IP'nin üstündeki `cmd_seq` bloğunu bulur, seçili testleri 64-bit makine koduna derler, `IMEM_CNT`/`IMEM_SUM` doğrulamasıyla yükleyip başlatır.
- **Sıfır PC komutu & sonradan bağlanma:** Test FPGA içinde periyodik döner; PC kapatılıp yeniden bağlansa bile **Oku / Bağlan** ile `D[255]` imzası (`0xA4292101`) tanınır ve yalnızca PCS D-mem'den toplam tur, geçen/kalan tur, test ve kanal bazlı kalma sayaçları, maksimum hat gürültüsü ve ilk hatanın özeti (tur, test, kanal, neden, beklenen/okunan) okunur.
- **Assembly dışa aktarma:** **.s Kaydet…** ile üretilen PCS assembly dosyası AXIL Studio PCS aracında incelenebilir.

Başarısız kontrollerde olası neden yazılır (logger kapalı, hat `11`, A/B ters, tüm bitler ters, hatta sinyal yok,
son hata kodları). Sonuçlar ağaçta test → kontrol → ölçüm olarak listelenir, **Raporu Kaydet…** ile `.txt` / `.json`
alınır. Test sonunda kart High Speed preset, Word Transmitter ve açık logger'larla bırakılır.

**Kart olmadan (RTL eş-simülasyonu):** `python main.py --cosim` uygulamayı gerçek RTL'e (GHDL synth + Verilator,
yoksa Icarus) bağlar; TX RTL içinde RX0'a ve TX BIT'e loopback bağlıdır, Test menüsü RTL'e karşı koşar
(`tests/test_selftest.py` aynı testleri RTL'de çalıştırır ve A/B ters / ters alıcı / kopuk hat tanılarını doğrular).
Simülatörle iletişim Linux / macOS'ta isimli FIFO, Windows'ta simülatörün stdin / stdout'u üzerinden yapılır.
`--sim` (dahili simülatör) ARINC hattını modellemediği için Test menüsü orada kapalıdır.

## RX Hat Yakalama

`cmd_seq` donanımı değişmez: sekme PCS'ye küçük bir yakalama programı yükler (`a429/linecap.py`, ≤ 96 komut).
Program seçili kanalların `STATUS` register'ını sürekli okur ve `LINE_HIGH` / `LINE_LOW` değiştiğinde D-mem'e
(256 kelime = 512 adet 16-bit kayıt) halka tampon olarak bir kayıt yazar; `R4` toplam kayıt sayacıdır.

- **Kayıt biçimi:** kenar kaydı `0 | hat bitleri (2K) | Δzaman (15−2K bit)`; her 32 kaydın başında ve Δ taşınca
  3 yarımlık tam **zaman işareti** (`0x8000|hatlar`, `TIMER[15:0]`, `TIMER[31:16]`). K = kanal sayısı; zaman nicemi
  1 kanalda 1 tick, K kanalda 4^(K−1) tick (50 MHz'de 20 / 80 / 320 / 1280 ns).
- **Kayıp tespiti:** PC `R4`'ü okur; halkanın yazılıp geçtiği kayıtlar geçersiz sayılır ve okuma bir sonraki zaman
  işaretinden sürer. Kaybolan kayıt sayısı ve aralığın başı / sonu kesin bilinir; waveform'da **turuncu taralı
  "okunamadı"** olarak çizilir, tabloda ve CSV'de ayrı satırdır.
- **UART uyarlamalı okuma:** okuyucu yazma hızını, gidiş-dönüş süresini ve kelime başına süreyi ölçer; geride kalırsa
  güvenli en yeni pencereye atlar. Hat boşken AXIL Studio **hbauto periyodik tarama** (`periodic_start`) ile yalnızca
  `R4` ve `TIMER` izlenir, UART boşta beklemez. ARINC kelimesi gelirken kenarlar PCS'de birikir, boşlukta boşaltılır.
- **32-bit TIMER sarması:** TIMER 0'dan devam eder; PC geçen süreyle sarmaları sayar ve kaydı kesintisiz (64-bit)
  zamana bağlar. Waveform ekseni göreli zaman ya da ham TIMER (`+n×2³²`) gösterebilir.
- **Waveform paneli:** simülasyon dalga formu görünümü; kanal başına **Birleşik** (HIGH/LOW/NULL tek iz),
  **Ayrı** (HIGH, LOW ayrı izler) veya **İkisi**; çözülen ARINC kelimeleri (etiket sekizlik, parite), A / B imleçleri
  (Δ süre, Hz, tick), yakınlaştırma / kaydırma, canlı takip ve CSV dışa aktarma.
- **Ölçülen gecikme (cmd_seq RTL, bus gecikmesi 3 çevrim):** bir hat değişimi en geç 26 (1 kanal) … 183 (4 kanal)
  çevrimde yakalanır. Birden çok kanalda, birbirine bu süreden yakın farklı kanal kenarları tek kayıtta birleşebilir.

Kart olmadan: `--sim` dahili simülatörü ARINC trafiği üreten bir PCS içerir (`a429/linecap_sim.py`).
`tests/test_linecap_rtl.py` programı Icarus ile gerçek `cmd_seq` RTL'inde koşturur (`AXIL_STUDIO_DIR`
ya da `../axil-studio`).

## Register Haritası (`arinc429_ip`, IP 2.2.0)

Register haritasının **tek kaynağı** `a429/ipmap.py`'dir: `vhdl/scripts/gen_axil_spec.py` buradan AXIL Studio
spec'ini (`.regspec.json` / `.axproj.json` / `arinc429.axlib.json`), AXIL Studio `axilgen` ile `arinc429_axil*.v`
dosyalarını ve top VHDL port bağlantılarını üretir; uygulama ve `--sim` simülatörü aynı haritayı kullanır.

İlgili küçük alanlar tek 32-bit register'da gruplanmıştır (IP 1.x'teki 128 register → 93; IP 2.1'de `TX_SCHED_COUNT` ile 94; IP 2.2'de kanal başına 3 akış register'ı ile 100):

| Register | Alanlar |
|---|---|
| `TX_CTRL` | `TRANSMITTER_EN[0]`, `MSG_SCHED_EN[1]`, `BUILDER_EN[2]`, `SCHED_EN[3]` |
| `TX_WORD` | ARINC Word düzeninde: `LABEL_VAL[7:0]`, `SDI[9:8]`, `DATA[28:10]`, `SSM[30:29]`, `PARITY_TYPE[31]` |
| `TX_EXT_LINE` | `HIGH[0]`, `LOW[1]` (hat override) |
| `TX_SCHED_COUNT` *(IP 2.1)* | Scheduler'ın göndereceği Word sayısı: `0` = sınırsız (SCHED_EN=0 olana kadar), `N` = tam N Word gönderip durur. Sayı başlangıçta iç kopyaya alınır; yeniden göndermek için `SCHED_EN` 0 → 1 |
| `TX_STATUS` | `BUSY[0]`, `SCHED_ACTIVE[1]`, `ACT_CFG[3:2]`, **`SCHED_DONE[4]`** *(IP 2.1: `TX_SCHED_COUNT` Word gönderildi, Scheduler durdu)* |
| `TX_CFG` / `{p}CFG` | `SEL[1:0]`, `APPLY[4]` (darbe) |
| `TX_CUST_TIMING` / `TX_ACT_TIMING` | `PULSE_DUR[15:0]`, `NULL_DUR[31:16]` |
| `{p}CUST_PULSE` / `{p}ACT_PULSE` | `MIN[15:0]`, `MAX[31:16]` |
| `{p}CUST_BIT` / `{p}ACT_BIT` | `MIN[15:0]`, `MAX[31:16]` |
| `{p}CUST_NOISE` / `{p}ACT_NOISE` | `PULSE_ERR[15:0]`, `NULL_ERR[31:16]` (clk) |
| `{p}CUST_FILTER` / `{p}ACT_FILTER` | `GLITCH_SIZE[15:0]`, `GAP_ERR[31:16]` (clk) |
| `{p}STATUS` | `FROZEN[4]`, `WORD_WRAP[5]`, `ERR_WRAP[6]`, `ACT_CFG[9:8]`, **`LINE_HIGH[12]`, `LINE_LOW[13]`, `SYNC_WAIT[14]`** (hat teşhisi) |
| `{p}ERR_RD_INFO` | `CODE[15:0]`, `ADDR[31:16]` |
| `{p}BIT_RD_PULSE` / `{p}BIT_RD_NULL` | `DUR[15:0]`, `ERR[31:16]` (`BIT_RD_NULL` okununca pointer +1) |
| `{p}LAST_WORD` *(IP 2.2)* | `TX_WORD` düzeninde: `LABEL_VAL[7:0]` (octal, hattaki ters sıra decoder'da çevrilmiş), `SDI[9:8]`, `DATA[28:10]`, `SSM[30:29]`, `PARITY[31]`; 32 bit tek okumada da okunur |
| `{p}WORD_STREAM` / `{p}ERR_STREAM` / `{p}BIT_STREAM` *(IP 2.2)* | Akış okuma: her okuma kaydın sıradaki parçası (Word 5, Error 4, Bit 2 parça), son parçada pointer +1. `RADDR` bir kez yazılıp sabit adresli tek burst (`R<5N>`) ile RAM baştan sona okunur; uygulama IP ≥ 2.2'de bunu kullanır, eski IP'de kayıt başına okur |
| `{p}CTRL` | `ENABLE[0]` (**IP 2.2: reset 1**, logger açık), `FREEZE[1]`, `CLEAR[2]` (darbe) |

`{p}` = `TB_` (TX BIT) veya `RX{n}_`. Tam liste: `vhdl/axil/arinc429_axil_regs.md`.

**Glitch penceresi (IP 2.1):** glitch filtresinin pencere sayacı (`glitch_win_cnt`) artık glitch *olayı* değil,
mevcut kararlı hat durumunda (pulse, null veya gap fazı) hattın glitch'li kaldığı **toplam clk sayısını** tutar:
kabul edilmeyen her aday durum bittiğinde süresi (1 … `GLITCH_SIZE` clk) eklenir, yeni kararlı durumda sıfırlanır.
Böylece `PULSE_ERR` / `NULL_ERR` / `GAP_ERR` limitleri (Config sekmesinde referans sürenin %'si olarak clk cinsinden
hesaplanır) ve Word / Bit Diagnostic kayıtlarındaki `GAP_ERR`, `BIT_RD_PULSE.ERR`, `BIT_RD_NULL.ERR` değerleri clk'tir.
Toplam sayaç (`glitch_total_cnt`) olay sayısı olarak kalır.

Uygulama içte eski **mantıksal adları** (`TX_LABEL`, `RX0_CUST_MIN_PULSE`, `TB_ERR_RD_CODE` …) kullanır;
`RegMap.resolve` bunları gruplanmış register'daki alana (IP 2.x) ya da aynı adlı register'a (IP 1.x) çözer.
Yazmalar register bazında birleştirilir ve register'ın diğer alanları korunur. Config tablolarında Studio'daki
fiziksel ad (`RX0_CUST_PULSE.MIN @ 0x4040[15:0]`) gösterilir. Eksik register varsa ilgili düğme devre dışı kalır.

## ARINC 429 IP (HDL)

IP'nin tasarım dokümanı (mimari, veri formatları, reset yapısı, üreticiden bağımsız kullanım, kaynak kullanımı ve
doğrulama): [`vhdl/doc/DESIGN.md`](vhdl/doc/DESIGN.md).

- **Yapılandırma:** üst modül `vhdl/rtl/arinc429_ip.vhd`, `vhdl/scripts/gen_axil_spec.py` ile üretilir. Sistem saati
  (`--clk-hz`, HS/LS preset'leri buna göre hesaplanır), kanal sayısı, RAM derinlikleri, Bit Diagnostic ve RAM stili
  (`--ram-style`) bu komutla seçilir:
  ```bash
  python vhdl/scripts/gen_axil_spec.py --clk-hz 50000000 --word-depth 64 --err-depth 64 --axil-studio ../axil-studio
  ```
- **AXIL Studio'dan yapılandırma:** aynı ayarlar AXIL Studio'nun içinden her örnek için ayrı seçilir; aynı
  tasarımda farklı ayarlı ARINC 429'lar olabilir. `generator/` klasöründeki üretici (`axil-generator.json`,
  `"wrap": false`) kütüphanedeki IP'ye (`"hdl_gen": "arinc429"`) bağlıdır. System Builder'da örnek seçilince sağ
  paneldeki *IP AYARLARI* kartında (ya da HDL Generator'da) *Configure…* saat, RX kanal sayısı, TX / TX BIT,
  Word / Error RAM derinliği, Bit Diagnostic, RAM stili ve top portlarını (paketli / düz S_AXI) sorar. Sonuç
  örneğe işlenir: örneğin register haritası değişir (Debug Bridge, C header ve adres penceresi izler), export'ta
  örneğe özel slave `<örnek>_axil.v` ve top `<örnek>_ip.vhd` yazılır. `vhdl/rtl` altındaki diğer dosyalar tüm
  örneklerce paylaşılır; depodaki `arinc429_ip.vhd` export'a girmez. Varsayılan ayarlar kütüphanedeki haritanın
  ve depodaki top'un aynısını (yalnızca modül adları örneğe göre) verir. Depo dosyalarını değiştirmek için komut
  satırı betiği kullanılır.
- **Hedef araçlar:** üreticiden bağımsız VHDL-93/2008; Intel Quartus, Microchip Libero ve AMD Vivado attribute'ları
  birlikte bulunur.
- **Doğrulama:**
  ```bash
  bash vhdl/scripts/run_tests.sh     # GHDL (VHDL-93 + VHDL-2008) + Icarus Verilog
  bash vhdl/scripts/run_formal.sh    # 13 formal ispat (GHDL synth + Yosys)
  pytest tests                       # uygulama + RTL eş-simülasyon testleri
  ```

## IP Durumu

**Kontrol** sekmesindeki **IP Durumu** (bağlanınca otomatik çalışır), RX/TB'nin *hiç kayıt tutmamasına ve hata da
vermemesine* yol açan durumları karttan okuyarak listeler ve tek tıkla düzeltir:

- `CTRL.ENABLE=0` (logger kapalı, Word ve hata kaydedilmez; IP 2.2'de reset değeri 1, önceki sürümlerde 0), `CTRL.FREEZE=1`, `GLOBAL_FREEZE=1`
- Hat teşhisi (`STATUS.LINE_HIGH/LINE_LOW/SYNC_WAIT` örneklenir): hat sürekli `11` (alıcı çıkışı ters / pull-up /
  besleme yok), decoder senkron bekliyor, hatta aktivite yok (bağlanmamış `rx_high/rx_low`)
- IP kimliği / sürümü (bitstream ile harita uyumu), `CLK_HZ` ile Config sekmesi saati, TX bit süresinin RX/TB
  kabul aralığında olması (HS/LS uyuşmazlığı), TX hat override modu

RX kartında da logger kapalıyken veya hat sorunu varken belirgin bir uyarı şeridi ve **Logger'ı Aç** düğmesi görünür.

## Dosyalar

- `.a429proj`: Proje paketi (ayarlar + tüm okumalar, ZIP). Eski sürümlerden kaydedilmiş projelerle uyumludur.
- `.a429cfg`: Config, okuma ve çözümleme ayarları (JSON).
- `.a429read`: Tek bir okuma oturumu (JSON).
- Bağlıyken çalışma ayarları ayrıca AXIL Studio projesinde (`set_settings`) saklanır.

## Teknik rapor

[`docs/teknik_rapor/A429_Test_Platformu_Teknik_Rapor.pdf`](docs/teknik_rapor/A429_Test_Platformu_Teknik_Rapor.pdf): "ARINC-429 Arayüzlerinin Test ve Doğrulaması için Yapılandırılabilir FPGA IP Çekirdeği ve Analiz Uygulaması Geliştirilmesi" teknik raporu. ARINC-429 ölçüm tanımları, IP çekirdeği mimarisi, A429 Konfigürasyon, Test ve Analiz Uygulaması (ekran görüntüleriyle), entegreye özgü alıcı/verici zamanlama hesapları, test senaryoları ve hata yeri tespitini içerir (kaynak `A429_Test_Platformu_Teknik_Rapor.typ`). Şekiller, sayısal veri, ekran görüntüleri ve PDF `pip install -r tools/elec_doc/requirements.txt` sonrasında `py tools/elec_doc/build_doc.py --shots` ile uygulamanın kendisinden yeniden üretilir.
