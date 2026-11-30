# ARINC 429 Hattının FPGA Zamanlama Pencerelerine Dönüştürülmesi: Elektriksel Model, Formüller ve Sayısal Çözüm

**Teknik doküman · A429 Tool**
**Kapsam:** `a429/model.py` (RX hesap motoru), `a429/txcfg.py` (TX hesap motoru), `a429/formulas.py` (uygulamadaki formül gösterimi)
**Şekiller ve sayısal tablolar:** `tools/elec_doc/gen_figures.py` ile uygulamanın kendi hesap motorundan üretilir ([sayilar.md](sayilar.md)). Dokümandaki her sayı bu çıktıyla aynıdır ve metinde elle yeniden hesaplanmıştır.

---

## Özet

ARINC 429 verisi hatta ±10 V genlikli, eğimli kenarlara sahip, toleranslı süreleri olan **analog** bir bipolar RZ dalga formu olarak taşınır. FPGA ise bu dalga formunu doğrudan görmez; alıcı entegrenin (HI-8591) ürettiği lojik darbeleri **clock sayısı** olarak ölçer. Bu doküman, ARINC 429 standardındaki zaman tanımlarından yola çıkarak FPGA'nın kabul etmesi gereken darbe, bit ve null sürelerinin en kötü durum pencerelerini **[MIN, MAX]** türetir ve bunları `CUST_*` register değerlerine ve HS/LS donanım preset'lerine çevirir. TX yönünde ise FPGA'nın ürettiği clock sayılarının line driver (HI-8597) üzerinden hatta hangi süreye dönüştüğü hesaplanır ve ARINC limitleriyle karşılaştırılır.

Model dört fiziksel etkiyi içerir: (i) doğrusal rampa ile alıcı eşiklerinin kesişmesinden doğan **eşik etkisi**, (ii) alıcı entegrenin **yayılım gecikmesi**, (iii) FPGA giriş eşiğinin alıcı çıkış rampası üzerindeki **konumu**, (iv) FPGA saatinin **kuantalaması ve toleransı**. Her etki ayrı bir aşamada, formülü, değişkenlerinin anlamı ve 50 MHz için sayısal çözümüyle verilir.

**Anahtar kelimeler:** ARINC 429, bipolar RZ, ½ bit time, rise/fall time, HI-8591, HI-8597, en kötü durum analizi, FPGA zamanlama penceresi.

---

## 1. Giriş

### 1.1 Problem

ARINC 429 alıcısı olarak çalışan bir FPGA, her bitin darbe (Pulse), bit ve null sürelerini sayar ve bu süreler belirli bir pencerenin dışına çıkarsa hata üretir. Pencere iki yönde yanlış seçilebilir:

- **Çok dar pencere:** standarda tam uygun bir verici reddedilir (yanlış alarm).
- **Çok geniş pencere:** bozuk bir sinyal kabul edilir (kaçırılan hata).

Doğru pencere, ARINC 429'un izin verdiği bütün dalga formlarının, alıcı ve FPGA zinciri üzerinden geçtikten sonra oluşturabileceği **en kısa** ve **en uzun** süreleri tam olarak kapsamalıdır.

### 1.2 Katkı ve yöntem

1. ARINC 429 zaman parametreleri ve **ölçüm noktaları** kaynaktan doğrulanır (§3).
2. Kullanılan bütün semboller tek tabloda tanımlanır (§4).
3. Sinyal zinciri ve model varsayımları açıklanır (§5).
4. RX hesabı sekiz aşamada türetilir (§6); TX hesabı beş aşamada (§7).
5. Her değerin datasheet garantisi mi yoksa mühendislik varsayımı mı olduğu açıkça ayrılır (§11).

### 1.3 Referans çalışma noktası

Aksi belirtilmedikçe sayısal örnekler şu nokta içindir: **High Speed (100 kbps), sistem saati f = 50 MHz, ±50 ppm, test toleransı ε = %5, alıcı HI-8591, FPGA giriş standardı LVCMOS33, line driver HI-8597.** Low Speed (12.5 kbps) sonuçları her aşamanın sonunda verilir.

---

## 2. Kaynaklar

| Kod | Belge | Kullanıldığı yer |
|---|---|---|
| **[R1]** | ARINC Specification 429 Part 1, *Mark 33 Digital Information Transfer System (DITS)*, Aeronautical Radio Inc. Ücretli ve telif korumalı bir standarttır; bu çalışmada aslına erişilemedi, değerler [R6] ve [R2]'den alındı. | Protokolün birincil kaynağı |
| **[R2]** | AIM GmbH, *Arinc 429 C/C++ based API – Programmer's Guide*, V9.8.0, Haziran 2022, AIM No. 60-12900-37-9.8.0. Bölüm 1.2 (s. 2) ve 1.3 (s. 3–5). | Hız, seviye, RZ formatı, word gap, bit sırası |
| **[R3]** | Holt Integrated Circuits, *HI-8591 ARINC 429 Line Receiver*, DS8591 Rev. H, 03/2013. | Alıcı eşikleri, gecikmeler, VCC, VOH/VOL |
| **[R4]** | Holt Integrated Circuits, *HI-8597 3.3V Single-Rail ARINC 429 Differential Line Driver*, DS8597 Rev. F, 07/2013 (Rev. K, 02/2017 ile karşılaştırıldı; değerler aynı). | Driver gecikmeleri, eğimler, Vdiff, VIH/VIL |
| **[R5]** | JEDEC JESD8C.01, LVTTL/LVCMOS 3.3 V arayüz standardı: VIL ≤ 0.8 V, VIH ≥ 2.0 V, VOH ≥ 2.4 V, VOL ≤ 0.4 V. | FPGA giriş/çıkış eşikleri |
| **[R6]** | AIM GmbH, *ARINC429 Specification Tutorial* (OVIEW429), v2.1, Kasım 2010. [R1] Part 1'i özetler. "Cable Characteristics" (s. 10), "Transmission Characteristics" (s. 11), "Waveform Parameters" (s. 12). | X, Y, rise/fall toleransları ve **ölçüm şekli**; empedanslar |

---

## 3. ARINC 429 elektriksel tanımları

### 3.1 Hız, seviyeler ve kodlama ([R2] s. 2–3, [R6] s. 11)

| Parametre | Değer | Kaynak ifadesi |
|---|---|---|
| Low Speed (LS) | 12.5 kHz; izinli aralık 12…14.5 kHz | "Low speed operation is stated at 12.5 kHz, with an actual allowable range of 12 to 14.5 kHz" |
| High Speed (HS) | 100 kHz ±1 % | "High speed operation is 100 kHz ± 1% allowed" |
| Kodlama | Bipolar Return-to-Zero; HIGH / NULL / LOW | Bit, ilk yarı periyotta HIGH ("1") veya LOW ("0"), ikinci yarıda NULL |
| Verici çıkışı | HIGH +10 V ±1 V · NULL 0 V ±0.5 V · LOW −10 V ±1 V | "TRANSMIT" tablosu |
| Alıcı girişi | HIGH +6.5…13 V · NULL +2.5…−2.5 V · LOW −6.5…−13 V | "RECEIVE" tablosu |
| Word Gap | En az 4 bit süresi NULL | "separated by at least 4 bit times of null" |
| Bit sırası | Label MSB önce; kalan 24 bit LSB önce | [R2] s. 4, Figure 4 |

![Şekil 2](fig/f2_dalga_formu.png)

### 3.2 Dalga formu zaman parametreleri ([R6] s. 12, "Waveform Parameters")

| Parametre | Sembol | High Speed | Low Speed |
|---|---|---|---|
| Bit Rate | R | 100 kbps ±1 % | 12 – 14.5 kbps ±1 % |
| 1 bit time | Y = T_bit | 10 µs ±2.5 % | (1/Bit rate) µs ±2.5 % |
| ½ bit time | X = T_½ | 5 µs ±5 % | (1 bit time/2) ±5 % |
| Rise Time | t_r | 1.5 µs ±0.5 µs | 10 µs ±5 µs |
| Fall Time | t_f | 1.5 µs ±0.5 µs | 10 µs ±5 µs |

Uygulamanın `SpecProfile` varsayılanları bu tabloyla birebir aynıdır. HI-8597 eğimleri (HS 1.0 / 1.5 / 2.0 µs, LS 5 / 10 / 15 µs) de aynı aralıklardır [R4].

### 3.3 Ölçüm noktaları: ARINC 429 Standart tanımı

Hesabın en kritik girdisi, X ve Y sürelerinin dalga formunun **hangi noktasından** ölçüldüğüdür. [R6] s. 12'deki şekil vektörel çizimdir; çizgilerin koordinatları PDF'ten doğrudan okunmuştur (PDF birimi):

| Şekildeki öğe | x başlangıç → bitiş | Dalga formundaki karşılığı |
|---|---|---|
| Rampa köşeleri | yükselme 162 → 207, düşme 270 → 315 | %0 ve %100 köşeleri |
| Rise Time oku | 167 → 204 | yükselen kenarın %10 → %90 noktaları (162 + 0.1·45 = 166.5; 162 + 0.9·45 = 202.5) |
| Fall Time oku | 274 → 310 | düşen kenarın %90 → %10 noktaları (270 + 4.5 = 274.5; 270 + 40.5 = 310.5) |
| **½ bit time oku** | **162 → 270** | **yükselen rampanın başladığı köşe (%0) → düşen rampanın başladığı köşe (%100)** |
| **1 bit time oku** | **162 → 378** | **yükselen rampanın başı → bir sonraki bitin geçiş başı** |

Buradan **ARINC 429 Standart** ölçüm tanımı çıkar (Şekil 1):

- **Rise Time t_r** ve **Fall Time t_f**: geçişin **%10 ile %90** seviyeleri arasındaki süre. %10–%90 tanımı **yalnız** bu iki parametre için geçerlidir.
- **½ bit time X**: yükselen rampanın **başladığı an** (seviyenin %0'ı) ile düşen rampanın **başladığı an** (seviyenin %100'ü) arasındaki süre.
- **1 bit time Y**: bir bitin yükselen rampasının başı ile bir sonraki bitin geçiş başı arasındaki süre.

![Şekil 1](fig/f1_olcum_tanimlari.png)

Matematiksel olarak, yükselen rampanın başlangıç anı t_R0, düşen rampanın başlangıç anı t_F0 ve bir sonraki bitin rampa başı t_R0' ise:

$$X = t_{F0} - t_{R0}, \qquad Y = t_{R0}' - t_{R0}$$

$$t_r = t(0.9A) - t(0.1A)\ \text{(yükselen)}, \qquad t_f = t(0.1A) - t(0.9A)\ \text{(düşen)}$$

### 3.4 Kablo ve empedans ([R6] s. 10)

- Kablo 78 Ω blendajlı bükümlü çift.
- Verici çıkış empedansı 75 Ω ±5 Ω (A ve B hatlarına eşit bölünmüş). HI-8597'de her pinde 37.5 Ω seri direnç vardır (Rev. K'da 35…40 Ω); toplam 70…80 Ω bu şartı sağlar [R4].
- Alıcı giriş empedansı en az 8 kΩ; bir hatta en fazla 20 alıcı.

> [R6] bir satıcı özetidir. Projede ARINC 429P1'in lisanslı bir kopyası varsa tablo ve şekil oradan da teyit edilebilir. Uygulamada bu değerlerin tamamı Profil tablosundan değiştirilebilir.

---

## 4. Semboller ve değişkenler

Bu bölüm, dokümanda geçen her sembolü, uygulamadaki kod adını, birimini ve anlamını tanımlar. MIN / NOM / MAX üçlüleri kodda `(min, nom, max)` tuple'ı olarak tutulur.

### 4.1 ARINC profili (`SpecProfile`)

| Sembol | Kod adı | Birim | Anlamı |
|---|---|---|---|
| R_MIN, R_NOM, R_MAX | `rate_min`, `rate_nom`, `rate_max` | kbps | Profilin izin verdiği en düşük / nominal / en yüksek bit hızı |
| δ_bit | `bit_tol` | oran | 1 bit time (Y) toleransı, ±2.5 % → 0.025 |
| δ_½ | `half_tol` | oran | ½ bit time (X) toleransı, ±5 % → 0.05 |
| t_r,NOM ± Δt_r | `rise_nom`, `rise_tol` | µs | Rise Time, %10→%90 |
| t_f,NOM ± Δt_f | `fall_nom`, `fall_tol` | µs | Fall Time, %90→%10 |
| A_MIN, A_MAX | `amp_min`, `amp_max` | V | Alıcı girişindeki diferansiyel genlik aralığı (6.5…13 V) |
| k | `k` | oran | %10–%90 aralığının tam rampaya oranı (doğrusal rampa için 0.8) |

### 4.2 Türetilen zaman büyüklükleri

| Sembol | Kod adı | Birim | Anlamı |
|---|---|---|---|
| T_bit | `tbit` | µs | 1 bit time penceresi (Y) |
| T_½ | `thalf` | µs | ½ bit time penceresi (X) |
| T_r, T_f | `Tr`, `Tf` | µs | **Tam** rampa süresi (%0→%100): T = t / k |
| c_r | `cr` | oran | X'in başladığı noktanın yükselen rampa üzerindeki konumu (ARINC 429 Standart: 0) |
| c_f | `cf` | oran | X'in bittiği noktanın düşen geçişteki seviyesi (ARINC 429 Standart: 1, yani %100) |
| x, y | `x1`, `x2`, `xn`, `y1`, `y2`, `yn` | oran | Eşiğin, X referans noktasına göre rampa üzerindeki konumu |
| E_r, E_f | `redge`, `fedge` | µs | Yükselen / düşen kenar eşik etkisi (darbeye eklenen süre) |
| D_r, D_f | `drise`, `dfall` | µs | Alıcı + FPGA'nın yükselen / düşen kenar gecikmesi |
| P, B, N | `pulse`, `bit`, `null` | µs | FPGA'da görülen Pulse, Bit, Null süreleri |

### 4.3 Alıcı entegre (`ICParams`, HI-8591)

| Sembol | Kod adı | Birim | Anlamı |
|---|---|---|---|
| V1 | `v_one` | V | One/Zero eşiği: giriş bu değeri geçince çıkış "ONE/ZERO" olur (latch set) |
| VN | `v_null` | V | Null eşiği: giriş bunun altına inince çıkış NULL olur (latch reset) |
| t_PLH, t_PHL | `tplh`, `tphl` | ns | Çıkışın yükselen / düşen kenar yayılım gecikmesi |
| t_rr, t_fr | `trr`, `tfr` | ns | Alıcı çıkışının %10→%90 geçiş süresi |
| VCC | `vcc` | V | Alıcı besleme gerilimi = çıkış salınımı |
| VOH_MIN, VOL_MAX | `voh_min`, `vol_max` | V | Alıcı çıkış seviyeleri |

### 4.4 FPGA ve saat

| Sembol | Kod adı | Birim | Anlamı |
|---|---|---|---|
| V_IL, V_IH | FPGA tablosu | V | FPGA giriş eşikleri (LVCMOS33: 0.8 / 2.0 V) |
| v | `fv` | oran | FPGA eşiğinin alıcı çıkış salınımına oranı: V_t / VCC |
| f | `clk_mhz` | MHz | Sistem saati |
| ppm | `ppm` | ppm | Saat toleransı (±) |
| f_lo, f_hi | `flo`, `fhi` | MHz | En yavaş ve en hızlı saat |
| ε | `err` | oran | Test toleransı (güvenlik payı) |
| C | `c[...]` | clk | Clock sayısına çevrilmiş pencere sınırı |

### 4.5 Line driver (`TxDriverParams`, HI-8597)

| Sembol | Kod adı | Birim | Anlamı |
|---|---|---|---|
| VIL_drv, VIH_drv | `vil_max`, `vih_min` | V | Driver TX1IN/TX0IN giriş eşikleri (0.3·VDD, 0.7·VDD) |
| t_plhx, t_phlx | `tplh`, `tphl` | ns | Girişten VDIFF'in **%10** noktasına yayılım gecikmesi ([R4] Figure 2) |
| skew | `skew_max` | ns | \|t_phlx − t_plhx\| en büyük farkı (varsayım) |
| t_r,drv, t_f,drv | `tr_hs`/`tr_ls`, `tf_hs`/`tf_ls` | µs | Driver çıkış eğimi (%10→%90), SLP pinine göre |
| Vdiff | `vdiff` | V | Diferansiyel çıkış genliği (9…11 V) |
| P_line | `line_pulse` | µs | Hattaki darbe, %10 → %10 noktaları arası (HI-8597 tanımı) |
| X_line | `line_x` | µs | Hattaki ½ bit time, ARINC 429 Standart tanımıyla |

---

## 5. Sinyal zinciri ve model varsayımları

### 5.1 Zincir

```
ARINC hattı (VDIFF, doğrusal rampa) ─► HI-8591 komparatörleri (V1, VN) ─► yayılım gecikmesi (t_PLH, t_PHL)
     ─► alıcı çıkış rampası (t_rr, t_fr) ─► FPGA giriş eşiği (v) ─► clock ile örnekleme (f ± ppm)
```

FPGA'da görülen darbe, hattaki X süresinin birebir kopyası değildir. Aradaki fark dört etkiden gelir:

1. **Eşik etkisi.** Hat 0 V'tan 10 V'a anında çıkmaz, rampa yapar. Alıcı rampanın başında değil, kendi eşiğini (V1 ≈ 6 V) geçtiğinde "ONE" der; darbenin başı **kısalır**. Darbe sonunda null eşiği (VN ≈ 3.3 V) düşen rampanın ortasında geçildiği için darbe **uzar**.
2. **Alıcı gecikmesi.** HI-8591 bir kenarı 0…1000 ns geç iletir [R3]. Yükselen ve düşen kenar gecikmeleri bağımsızdır.
3. **FPGA giriş eşiği.** Alıcı çıkışının 0→VCC geçişi sonlu sürer; FPGA kenarı V_IL…V_IH arasında bir noktada algılar.
4. **Clock kuantalaması.** FPGA süreyi tam clock sayısı olarak ölçer; saat de ±ppm toleranslıdır.

### 5.2 Varsayımlar

- **V1. Doğrusal rampa.** Kenarlar doğrusal kabul edilir. Gerçek kenar RC benzeri olabilir; %10–%90 tanımı bu farkı sınırlar.
- **V2. k = 0.8.** Doğrusal bir rampada %10–%90 aralığı tam rampanın %80'idir. Tam rampa süresi:

$$T_r=\frac{t_r}{k},\qquad T_f=\frac{t_f}{k}$$

  Örnek: HS nominal için T_r = 1.5 / 0.8 = 1.875 µs.
- **V3. Kablo etkisi** (uzunluk, stub, alıcı sayısı) ayrıca modellenmez; A_MIN…A_MAX (6.5…13 V) aralığı ve eğim toleransıyla kapsanır.
- **V4. En kötü durum köşeleri.** Her süre için üç senaryo hesaplanır:
  - **Pmin:** bütün etkiler darbeyi **kısaltacak** yönde seçilir.
  - **NOM:** tipik değerler.
  - **Pmax:** bütün etkiler darbeyi **uzatacak** yönde seçilir.

---

## 6. RX hesabı

### Aşama 1: Bit ve ½ bit pencereleri

**Amaç:** Standardın izin verdiği en kısa ve en uzun X ve Y sürelerini bulmak.

$$T_{bit,MIN}=\frac{1000}{R_{MAX}}(1-\delta_{bit}),\qquad T_{bit,NOM}=\frac{1000}{R_{NOM}},\qquad T_{bit,MAX}=\frac{1000}{R_{MIN}}(1+\delta_{bit})$$

$$T_{½,MIN}=\frac{1000}{2R_{MAX}}(1-\delta_{½}),\qquad T_{½,NOM}=\frac{T_{bit,NOM}}{2},\qquad T_{½,MAX}=\frac{1000}{2R_{MIN}}(1+\delta_{½})$$

- **1000 / R:** R kbps cinsinden olduğu için bit süresini µs olarak verir.
- **En hızlı hız MIN'e, en yavaş hız MAX'a:** LS profilinde (12…14.5 kbps) alıcı aralıktaki her hızı kabul etmek zorundadır; pencere en kısa ve en uzun bitleri kapsayacak şekilde açılır.
- **±1 % hız toleransı neden ayrıca eklenmiyor?** HS'te 100 kHz ±1 % bit süresini 9.90…10.10 µs yapar; bu aralık ±2.5 %'lik Y penceresinin (9.75…10.25 µs) içindedir. LS'te 12…14.5 kbps ±1 % → 68.28…84.18 µs, uygulamanın 12–14.5k penceresi (67.24…85.42 µs) tarafından kapsanır.

| | MIN | NOM | MAX |
|---|---|---|---|
| HS T_bit | 1000/100·0.975 = **9.75** | **10** | 1000/100·1.025 = **10.25** µs |
| HS T_½ | 5·0.95 = **4.75** | **5** | 5·1.05 = **5.25** µs |
| LS 12.5k T_bit / T_½ | **78 / 38** | **80 / 40** | **82 / 42** µs |
| LS 12–14.5k T_bit | 1000/14.5·0.975 = **67.241** | **80** | 1000/12·1.025 = **85.417** µs |

### Aşama 2: X'in ölçüm referansı (`half_ref`)

**Amaç:** X'in rampanın hangi noktasında başlayıp bittiğini sabitlemek. Bu seçim, Aşama 3'teki eşik etkisi formüllerinde c_r ve c_f katsayılarını belirler.

- **c_r:** X'in başladığı noktanın yükselen rampa üzerindeki konumu (tam rampanın oranı olarak).
- **c_f:** X'in bittiği noktanın düşen geçişteki **seviyesi** (A'ya oranı).

| Seçenek | X'in başlangıcı | X'in bitişi | c_r | c_f |
|---|---|---|---|---|
| **ARINC 429 Standart** (varsayılan) | yükselen rampanın başı (%0) | düşen rampanın başı (%100 seviyesi) | **0** | **1** |
| %50 – %50 | yükselen kenarın %50 noktası | düşen kenarın %50 noktası | 0.5 | 0.5 |

Varsayılan seçenek [R6] s. 12 şeklinin birebir karşılığıdır (§3.3). Eski sürümlerde kullanılan "ARINC (Rise → Fall başlangıcı)", "ARINC (rise başı → fall başı)" ve "ARINC (%10 → %10)" adlarıyla kaydedilmiş proje dosyaları açıldığında otomatik olarak "ARINC 429 Standart"a çevrilir.

### Aşama 3: Eşik etkisi (E_r, E_f)

**Amaç:** Alıcının darbeyi, X'in başlangıç ve bitiş noktalarına göre ne kadar geç başlatıp ne kadar geç bitirdiğini bulmak.

**Rampa modeli.** Zaman 0 = yükselen rampanın başı. Giriş, T_r = t_r/k süresinde 0'dan A'ya doğrusal yükselir. Alıcı girişinin V1'i geçtiği an:

$$t_{on}=\frac{V_1}{A}\cdot T_r=\frac{V_1}{A}\cdot\frac{t_r}{k}$$

**Yükselen kenar.** X, c_r·T_r anında başlar. Alıcı darbeyi bu noktadan (V1/A − c_r)·T_r kadar sonra başlatır; darbe bu kadar **kısalır**:

$$x=\frac{V_1}{A}-c_r,\qquad E_r=-x\cdot\frac{t_r}{k}$$

**Düşen kenar.** X, düşen geçişin c_f seviyesinde biter; düşen rampa bu noktadan (1 − c_f)·T_f önce başlar. Giriş VN'nin altına, rampa başından (1 − VN/A)·T_f sonra iner. Bu an X'in bitişinden (c_f − VN/A)·T_f sonradır; darbe bu kadar **uzar**:

$$y=c_f-\frac{V_N}{A},\qquad E_f=y\cdot\frac{t_f}{k}$$

ARINC 429 Standart tanımında (c_r = 0, c_f = 1) formüller sadeleşir:

$$E_r=-\frac{V_1}{A}\cdot\frac{t_r}{k},\qquad E_f=\left(1-\frac{V_N}{A}\right)\cdot\frac{t_f}{k}$$

Yani E_r, rampa başından V1 eşiğine kadar geçen süre; E_f ise düşen rampa başından VN eşiğine kadar geçen süredir.

**En kötü köşelerin seçimi.**

| Senaryo | x | y | Eğim seçimi |
|---|---|---|---|
| **Pmin** (darbe en kısa) | x₁ = V1_MAX / A_MIN − c_r (en büyük x) | y₁ = c_f − VN_MAX / A_MIN (en küçük y) | t_MIN ve t_MAX denenir, **küçük** sonuç alınır: E_r = min(−x₁·t_r,MIN/k, −x₁·t_r,MAX/k) |
| **NOM** | x_N = V1_NOM / 10 V − c_r | y_N = c_f − VN_NOM / 10 V | t_NOM |
| **Pmax** (darbe en uzun) | x₂ = V1_MIN / A_MAX − c_r | y₂ = c_f − VN_MIN / A_MAX | **büyük** sonuç alınır |

`min(...)`/`max(...)` ile iki ucun denenmesi, x veya y'nin işareti ne olursa olsun (örneğin %50 referansında x negatif olabilir) doğru ucun seçilmesini sağlar. NOM'da A = 10 V ([R3] VDIN TYP) kullanılır.

**HS sayısal çözüm (c_r = 0, c_f = 1):**

| | Pmin | NOM | Pmax |
|---|---|---|---|
| x | 6.5/6.5 − 0 = **1.00000** | 6.0/10 = **0.6** | 5.5/13 = **0.42308** |
| E_r | min(−1·1.0/0.8, −1·2.0/0.8) = **−2.50000** | −0.6·1.5/0.8 = **−1.12500** | max(−0.42308·1.0/0.8, −0.42308·2.0/0.8) = **−0.52885** µs |
| y | 1 − 4.0/6.5 = **0.38462** | 1 − 3.3/10 = **0.67** | 1 − 2.5/13 = **0.80769** |
| E_f | min(0.38462·1.0/0.8, 0.38462·2.0/0.8) = **0.48077** | 0.67·1.5/0.8 = **1.25625** | max(0.80769·1.0/0.8, 0.80769·2.0/0.8) = **2.01923** µs |

Pmin köşesinde V1_MAX = A_MIN = 6.5 V'tur (x = 1): alıcı darbeyi ancak rampanın tepesinde tanır. ARINC ve HI-8591 bu noktayı (6.5 V) garanti eder; Pmin bu sınırın ötesine geçemez.

**LS 12.5k:** E_r = **−18.750 / −7.500 / −2.644 µs**, E_f = **2.404 / 8.375 / 15.144 µs** (aynı x, y; eğimler 5 / 10 / 15 µs).

Şekil 3 ve 4'te üç senaryonun giriş rampası, eşik kesişimleri (siyah noktalar), X'in ölçüm noktaları (kareler) ve FPGA'da görülen darbe birlikte gösterilir.

![Şekil 3](fig/f3_rx_esik_hs.png)

![Şekil 4](fig/f4_rx_esik_ls.png)

### Aşama 4: FPGA giriş eşiğinin oranı (v)

**Amaç:** FPGA'nın alıcı çıkış rampasının hangi noktasında kenar algıladığını oran olarak ifade etmek.

Alıcı çıkışı 0'dan VCC'ye salınır. FPGA kenarı V_IL_MAX ile V_IH_MIN arasında bir noktada algılar:

$$v_{low}=\frac{V_{IL}}{V_{CC,MAX}},\qquad v_{NOM}=\frac{V_{IL}+V_{IH}}{2\,V_{CC,NOM}},\qquad v_{high}=\frac{V_{IH}}{V_{CC,MIN}}$$

- **v_low:** eşiğin salınımın en alt noktasında olduğu durum (yükselen kenar en erken algılanır).
- **v_high:** eşiğin en üst noktasında olduğu durum (yükselen kenar en geç algılanır).

LVCMOS33 [R5] için: v_low = 0.8/3.63 = **0.22039**, v_NOM = 1.4/3.3 = **0.42424**, v_high = 2.0/2.97 = **0.67340**.

Pmin'de her iki kenarda **aynı** fiziksel eşik (v_high) kullanılır: yükselen kenar geç, düşen kenar erken algılanır. Pmax'ta v_low kullanılır.

### Aşama 5: Alıcı + FPGA kenar gecikmesi (D_r, D_f)

**Amaç:** Komparatörün eşik geçiş anından FPGA'nın kenarı algıladığı ana kadar geçen süreyi bulmak.

**Gecikmenin yorumu.** [R3] Figure 3, t_PLHR/t_PHLR'yi diferansiyel giriş kenarından çıkış kenarına kadar tanımlar; şekilde yüzde değeri yoktur. Model bunu şöyle yorumlar: gecikme **komparatörün eşik geçiş anından** çıkışın **%50** noktasına kadardır. Gerekçe: datasheet test koşulunda giriş eğimi verilmemiştir; giriş eğimine bağlı olmayan tek anlamlı başlangıç noktası komparatörün tetiklendiği andır. Girişin eğime bağlı kısmı zaten Aşama 3'te hesaplanmıştır.

**Formül.** Çıkış t (t_rr veya t_fr, %10→%90) sürede doğrusal geçer; tam rampa t/0.8'dir. FPGA eşiği v, %50 noktasından (v − 0.5)·t/0.8 kadar sonra (yükselen kenar) veya önce (düşen kenar) yer alır. Çıkış rampası eşik anından önce başlayamayacağı için (nedensellik) %50 noktası en erken ½·t/0.8 anındadır:

$$G_r(t_P,t,v)=\max\!\left(t_P,\ \frac{0.5\,t}{0.8}\right)+\frac{(v-0.5)\,t}{0.8},\qquad G_f(t_P,t,v)=\max\!\left(t_P,\ \frac{0.5\,t}{0.8}\right)+\frac{(0.5-v)\,t}{0.8}\quad[\text{ns}]$$

- **t_P:** alıcının yayılım gecikmesi (t_PLH veya t_PHL).
- **t:** alıcı çıkışının %10→%90 geçiş süresi (t_rr veya t_fr).
- **v:** Aşama 4'teki FPGA eşik oranı.

G, t'ye göre parça parça doğrusal ve **konvekstir** (Şekil 5). Bu yüzden maksimumu aralığın uçlarında, minimumu ise uçlarda veya kırılma noktasında (½·t/0.8 = t_P → t = 1.6·t_P) bulunur. Kod bu noktaları açıkça dener (`edge_delays`, `_median`).

![Şekil 5](fig/f5_kenar_gecikmesi.png)

**Seçim kuralı:** Pmin için D_r büyük, D_f küçük; Pmax için tersi.

| | Pmin | NOM | Pmax |
|---|---|---|---|
| D_r | max_t G_r(1000, t, 0.6734); t = 50 ns: 1000 + 0.1734·62.5 = **1.01084 µs** | G_r(600, 15, 0.42424) = 600 − 1.42 = **0.59858 µs** | min_t G_r(0, t, 0.2204); t = 0: **0 µs** |
| D_f | min_t G_f(0, t, 0.6734); t = 0: **0 µs** | 600 + 1.42 = **0.60142 µs** | max_t G_f(1000, t, 0.2204); t = 50 ns: 1000 + 0.2796·62.5 = **1.01748 µs** |

Gecikmeler bit hızına bağlı değildir; HS ve LS için aynıdır.

### Aşama 6: FPGA'da görülen Pulse, Bit ve Null

**Amaç:** Önceki aşamaların sonuçlarını birleştirerek FPGA'nın ölçeceği süreleri bulmak.

$$P = T_{½}+E_r+E_f+D_f-D_r$$

- **T_½:** standarttaki darbe süresi (Aşama 1).
- **E_r (negatif):** darbe başının eşik nedeniyle gecikmesi.
- **E_f (pozitif):** darbe sonunun eşik nedeniyle gecikmesi.
- **D_f − D_r:** alıcı + FPGA gecikmelerinin farkı (Aşama 5).

$$B=T_{bit},\qquad N_{MIN}=\max(0,\ B_{MIN}-P_{MAX}),\quad N_{NOM}=B_{NOM}-P_{NOM},\quad N_{MAX}=B_{MAX}-P_{MIN}$$

Bit süresi gecikmelerden etkilenmez: ardışık iki yükselen kenar aynı gecikmeyle kayar. Null penceresi, bit ve pulse sınırlarının en kötü birleşiminden çıkarılır; bu muhafazakâr bir seçimdir.

![Şekil 6](fig/f6_pulse_butcesi_hs.png)

| HS | Pmin | NOM | Pmax |
|---|---|---|---|
| P | 4.75 − 2.5 + 0.48077 + 0 − 1.01084 = **1.71993** | 5 − 1.125 + 1.25625 + 0.60142 − 0.59858 = **5.13409** | 5.25 − 0.52885 + 2.01923 + 1.01748 − 0 = **7.75786** µs |
| B | **9.75** | **10** | **10.25** µs |
| N | 9.75 − 7.75786 = **1.99214** | 10 − 5.13409 = **4.86591** | 10.25 − 1.71993 = **8.53007** µs |

![Şekil 7](fig/f7_pulse_butcesi_ls.png)

**LS 12.5k:**
- P_MIN = 38 − 18.75 + 2.40385 + 0 − 1.01084 = **20.64301 µs**
- P_NOM = **40.87784 µs**
- P_MAX = 42 − 2.64423 + 15.14423 + 1.01748 − 0 = **55.51748 µs**
- N = **22.48252 / 39.12216 / 61.35699 µs**

### Aşama 7: Test toleransı ve clock kuantalaması

**Amaç:** µs cinsinden pencereyi, sınırdaki geçerli bir darbeyi asla reddetmeyecek şekilde clock sayısına çevirmek.

$$f_{lo}=f\left(1-\frac{ppm}{10^6}\right),\qquad f_{hi}=f\left(1+\frac{ppm}{10^6}\right)$$

$$C_{MIN}=\left\lfloor S_{MIN}\,(1-\varepsilon)\cdot f_{lo}\right\rfloor,\qquad C_{MAX}=\left\lceil S_{MAX}\,(1+\varepsilon)\cdot f_{hi}\right\rceil$$

- **S:** pencere sınırı olan süre (P, B veya N), µs.
- **ε:** test toleransı; pencereyi her iki yönde genişletir.
- **f_lo ve floor (MIN için):** saat yavaşsa aynı süre daha az clock ile sayılır; aşağı yuvarlamak pencereyi genişletir.
- **f_hi ve ceil (MAX için):** simetrik olarak tersi.

50 MHz, ±50 ppm için f_lo = 49.9975 MHz, f_hi = 50.0025 MHz.

| HS | µs (ε dahil) | × f | clk |
|---|---|---|---|
| Min Pulse | 1.71993·0.95 = 1.63394 | ×49.9975 = 81.69 | **81** |
| Max Pulse | 7.75786·1.05 = 8.14575 | ×50.0025 = 407.31 | **408** |
| Min Bit | 9.75·0.95 = 9.2625 | ×49.9975 = 463.10 | **463** |
| Max Bit | 10.25·1.05 = 10.7625 | ×50.0025 = 538.15 | **539** |
| Min Null | 1.99214·0.95 = 1.89253 | ×49.9975 = 94.62 | **94** |
| Max Null | 8.53007·1.05 = 8.95657 | ×50.0025 = 447.85 | **448** |

**LS 12.5k:** Min/Max Pulse **980 / 2915**, Min/Max Bit **3704 / 4306**, Min/Max Null **1067 / 3222** clk.

Bu değerler `vhdl/rtl/a429_presets_pkg.vhd` ve `vhdl/rtl/arinc429_ip.vhd` içindeki 50 MHz preset sabitleriyle aynıdır (`a429/presets.py` aynı hesap motorunu kullanır).

![Şekil 8](fig/f8_pencereler_hs.png)
![Şekil 9](fig/f9_pencereler_ls.png)

### Aşama 8: Türetilen limitler ve tutarlılık kontrolleri

| Değer | Formül | HS | LS 12.5k |
|---|---|---|---|
| Word Gap referansı | C_gap = 4·C_bit,MIN | 4·463 = **1852** | **14816** |
| Glitch Filter Size | max(1, ⌊C_ref·r⌋), C_ref = Min Pulse, r = 0.25 | ⌊81·0.25⌋ = **20** | ⌊980·0.25⌋ = **245** |
| Pulse Glitch Error | ⌊C_P,ref·0.10⌋ | ⌊81·0.1⌋ = **8** | **98** |
| Null Glitch Error | ⌊C_N,ref·0.10⌋ | ⌊94·0.1⌋ = **9** | **106** |
| Gap Glitch Error | ⌊C_gap·0.10⌋ | **185** | **1481** |

**Word Gap referansı neden 4·Min Bit?** [R2]'ye göre word'ler arasında en az 4 bit süresi NULL bulunur. Word içindeki iki bit arasındaki null en fazla N_MAX'tır (HS'te 448 clk ≈ 0.9 bit). 4·C_bit,MIN eşiği bu iki durumu güvenle ayırır: word içi null eşiğe ulaşamaz, gerçek bir gap ise eşiği her zaman aşar.

Glitch filtresi ve glitch hata oranları (0.25 ve 0.10) **tasarım tercihidir**; bir standarttan gelmez.

**Otomatik kontroller (`compute().checks`):**

| Kontrol | Formül | HS sonucu |
|---|---|---|
| Alıcı en zayıf sinyali tanır | V1_MAX ≤ A_MIN | 6.5 ≤ 6.5 ✓ |
| Eşikler çakışmaz | VN_MAX < V1_MIN | 4.0 < 5.5 ✓ |
| Pulse tepesinde düz bölge var | T_½,MIN − (1 − c_r)·t_r,MAX/k − (1 − c_f)·t_f,MAX/k > 0 | 4.75 − 1·2.5 − 0·2.5 = **2.25 µs** ✓ |
| Darbe pozitif | Min Pulse > 0 | ✓ |
| Glitch filtresi gerçek darbeleri silmez | GF < Min Pulse ve GF < Min Null | 20 < 81, 20 < 94 ✓ |
| Pulse ve bit pencereleri ayrık | Max Pulse < Min Bit | 8.15 < 9.26 µs ✓ |
| Alıcı FPGA'yı doğru seviyede sürer | VOH_MIN ≥ V_IH, VOL_MAX ≤ V_IL | 2.4 ≥ 2.0, 0.4 ≤ 0.8 ✓ |

Düz bölge kontrolü, ARINC 429 Standart tanımında "yükselen rampa, düşen rampa başlamadan tamamlanmalı" koşuluna indirgenir: X_MIN > T_r,MAX. LS 12.5k'de 38 − 18.75 = 19.25 µs ✓. Varsayılan HS ve LS profillerinin hepsinde kontroller geçer.

---

## 7. TX hesabı

![Şekil 10](fig/f10_tx_hs.png)

### Aşama 1: Clock sayıları

$$C_{bit}=\max(2,\ \mathrm{round}(T_{bit,NOM}\,f)),\qquad C_{pulse}=\mathrm{round}(T_{½,NOM}\,f),\qquad C_{null}=C_{bit}-C_{pulse},\qquad C_{gap}=4\,C_{bit}$$

- HS: Bit / Pulse / Null = **500 / 250 / 250**, gap **2000** clk.
- LS 12.5k: **4000 / 2000 / 2000**, gap **16000** clk.

"Gecikme telafisi" seçeneği açıksa C_pulse, nominal (t_PHL − t_PLH + Δ_thr) kadar kısaltılır. "Gap marjı" açıksa C_gap = ⌈4·T_bit·f_hi⌉ olur.

> RTL notu: `a429_tx_transmitter`, 32. bitin NULL süresinden sonra gap_dur kadar ek NULL üretir. Hattaki toplam NULL bu yüzden C_null + C_gap'tir (HS: 45 µs); [R2]'deki "en az 4 bit" şartını aşar.

### Aşama 2: Hattaki darbe süresi (HI-8597 tanımıyla)

FPGA çıkışı f_lo…f_hi aralığındaki saatle sayıldığından:

$$P_{FPGA}=\left(\frac{C_{pulse}}{f_{hi}},\ \frac{C_{pulse}}{f},\ \frac{C_{pulse}}{f_{lo}}\right)$$

Hattaki darbe:

$$P_{line}=P_{FPGA}+\Delta_{thr}+\Delta_{drv}$$

- **Δ_thr — FPGA kenarı ile driver giriş eşiği arasındaki kayma.** HI-8597, TX1IN'i VIL = 0.3·VDD ile VIH = 0.7·VDD arasında algılar ([R4] Table 3; 3.3 V'ta 0.99 / 2.31 V). FPGA çıkış kenarı LVCMOS33 için 3 ns (%10–%90) varsayılır:

$$\Delta_{thr}(v)=\frac{(0.5-v)\,t_{f,FPGA}-(v-0.5)\,t_{r,FPGA}}{0.8}$$

  v = 0.7 için −1.5 ns, v = 0.3 için +1.5 ns; etki nanosaniye mertebesindedir.
- **Δ_drv = t_phlx − t_plhx — driver gecikme asimetrisi.** [R4] Table 5: t_phlx = t_plhx = **500 ns tipik**; MIN/MAX verilmemiştir. Uygulama asimetriyi **±150 ns** varsayar (`skew_max`, §11).

**Ölçüm noktası.** [R4] Figure 2, t_plhx'i TX1IN kenarından VDIFF'in **%10** noktasına, t_phlx'i de düşen geçişin %10 noktasına (seviyenin %90'ı) kadar tanımlar. Bu yüzden P_line, iki geçişin **%10 noktaları** arasındaki süredir. Bu bir **datasheet** tanımıdır ve ARINC 429 Standart X tanımıyla aynı değildir; dönüşüm Aşama 3'te yapılır.

### Aşama 3: Hattaki ½ bit time (ARINC 429 Standart tanımıyla)

**Amaç:** HI-8597'nin %10 noktaları arasında tanımlı darbesini, ARINC'in rampa başından rampa başına tanımlı X'ine çevirmek.

Yükselen rampa, %10 noktasından 0.1·T_r önce başlar. Düşen rampa, düşen geçişin %10 noktasından (seviyenin %90'ı) 0.1·T_f önce başlar. Dolayısıyla:

$$t_{R0}=t_{on,10}-0.1\,T_r,\qquad t_{F0}=t_{off,10}-0.1\,T_f$$

$$X_{line}=t_{F0}-t_{R0}=P_{line}+0.1\,(T_r-T_f)$$

- **T_r, T_f:** driver'ın tam rampa süreleri (t_r,drv / 0.8, t_f,drv / 0.8).
- **Köşe eşleşmesi:** aynı driver ve aynı SLP ayarında yükselen ve düşen eğim aynı RC devresinden gelir; MIN darbe en yavaş eğimle, MAX darbe en hızlı eğimle birlikte alınır (T_r ve T_f aynı köşeden).

Varsayılan HI-8597'de t_r,drv = t_f,drv olduğundan X_line = P_line'dır.

| HS | MIN | NOM | MAX |
|---|---|---|---|
| P_FPGA | 250/50.0025 = 4.99975 | 5.00000 | 5.00025 µs |
| Δ_thr | −0.0015 | 0 | +0.0015 µs |
| Δ_drv | −0.150 | 0 | +0.150 µs |
| P_line (%10 → %10) | 4.84825 | 5.00000 | 5.15175 µs |
| 0.1·(T_r − T_f) | 0 | 0 | 0 µs |
| **X_line (ARINC 429 Standart)** | **4.84825** | **5.00000** | **5.15175 µs** |
| ARINC X penceresi | 4.75 | 5.00 | 5.25 µs ✓ |

LS 12.5k: X_line = **39.8465 / 40 / 40.1535 µs**, pencere 38…42 µs ✓.

### Aşama 4: Eğim ve düz bölgeler

HI-8597'nin SLP pini profile göre seçilir: R > 14.5 kbps ise SLP = 1 (1.5 µs), değilse SLP = 0 (10 µs) [R4] Table 1. Darbe tepesindeki ve null fazındaki düz bölge, rampa başlarından hesaplanır:

$$\text{Pulse düz bölgesi}=X_{line}-T_r=P_{line}-0.9\,T_r-0.1\,T_f$$

$$\text{Null düz bölgesi}=N_{line}-0.9\,T_f-0.1\,T_r$$

- HS MIN: 4.84825 − (0.9·2.5 + 0.1·2.5) = **2.348 µs > 0** ✓
- LS MIN: **21.10 µs > 0** ✓

Pozitif düz bölge, sinyalin tam genliğe (Vdiff ≥ 9 V) ulaşıp tekrar 0 V'a döndüğünü gösterir.

![Şekil 11](fig/f11_tx_ls.png)

### Aşama 5: TX kontrolleri

| Kontrol | Sonuç (HS) |
|---|---|
| FPGA VOH ≥ driver VIH, FPGA VOL ≤ driver VIL | 2.4 ≥ 2.31 ✓, 0.4 ≤ 0.99 ✓ |
| Gerçek bit hızı sapması ≤ ±1 % | ±50 ppm → 0.005 % ✓ |
| Hattaki Y ARINC penceresinde | 9.9995…10.0005 ⊂ 9.75…10.25 µs ✓ |
| Hattaki **X_line** ARINC penceresinde | 4.848…5.152 ⊂ 4.75…5.25 µs ✓ |
| Gap ≥ 4·T_bit,MIN | 39.998 ≥ 39.0 µs ✓ |
| Driver eğimleri ARINC aralığında | 1.0…2.0 ⊂ 1.0…2.0 µs ✓ (LS 5…15 ⊂ 5…15 µs ✓) |
| Vdiff ARINC TX limitinde | 9…11 V ✓ |

---

## 8. TX → RX uyumu

Şekil 8 ve 9, TX'in ürettiği nominal değerlerin (HS: 250 / 500 / 250 clk) RX kabul pencerelerinin içinde kaldığını gösterir. HS Pulse penceresi **81…408 clk**, Bit penceresi **463…539 clk**, Null penceresi **94…448 clk**'tir. Bu yüzden loopback testi, kenar köşelerinde bile pencere dışına çıkmaz.

---

## 9. Hesap zincirinin özeti

```
ARINC profili ([R2]/[R6]) ─┐
                           ├─► T_bit, T_½, t_r, t_f, A ─► E_r, E_f (eşik, c_r = 0, c_f = 1) ─┐
HI-8591 ([R3]) ────────────┤                                                                 ├─► P, B, N (µs) ─► ε, ppm ─► floor/ceil ─► CUST_* / preset (clk)
FPGA I/O ([R5]) ───────────┴─► v ─► D_r, D_f (gecikme) ──────────────────────────────────────┘

TX: clk (round) ─► ±ppm ─► + Δ_thr + Δ_drv (HI-8597 [R4]) ─► P_line (%10→%10) ─► X_line = P_line + 0.1·(T_r − T_f) ─► ARINC limit kontrolü
```

**Formül özeti (ARINC 429 Standart, c_r = 0, c_f = 1):**

| Büyüklük | Formül |
|---|---|
| Bit penceresi | T_bit = 1000/R · (1 ± δ_bit) |
| ½ bit penceresi | T_½ = 1000/(2R) · (1 ± δ_½) |
| Tam rampa | T = t / k, k = 0.8 |
| Yükselen eşik etkisi | E_r = −(V1/A)·t_r/k |
| Düşen eşik etkisi | E_f = (1 − VN/A)·t_f/k |
| Kenar gecikmesi | G = max(t_P, 0.5·t/0.8) ± (v − 0.5)·t/0.8 |
| FPGA'da Pulse | P = T_½ + E_r + E_f + D_f − D_r |
| Null | N_MIN = B_MIN − P_MAX, N_MAX = B_MAX − P_MIN |
| Clock | C_MIN = ⌊S(1 − ε)·f_lo⌋, C_MAX = ⌈S(1 + ε)·f_hi⌉ |
| TX hattaki X | X_line = P_FPGA + Δ_thr + Δ_drv + 0.1·(T_r − T_f) |

---

## 10. Doğrulama

- Python test paketi (`tests/`): **53 test geçti, 5 atlandı** (atlananlar donanım/araç gerektiren testlerdir).
- 50 MHz preset'leri `a429/presets.py` ile yeniden hesaplandı ve `a429_presets_pkg.vhd` / `arinc429_ip.vhd` sabitleriyle karşılaştırıldı: HS 20 / 81 / 408 / 463 / 539 / 8 / 9 / 185, LS 245 / 980 / 2915 / 3704 / 4306 / 98 / 106 / 1481 clk.
- Bu dokümandaki bütün ara değerler elle yeniden hesaplandı ve [sayilar.md](sayilar.md) ile karşılaştırıldı.

---

## 11. Hassasiyet ve sınırlar

- **En baskın etki eşik etkisidir.** HS'te |E_r| + |E_f| 3 µs'yi aşar; alıcı gecikmesi ±1 µs civarındadır. Pmin'in küçük çıkmasının (1.72 µs) nedeni, en zayıf geçerli genlik (6.5 V), en yüksek eşik (6.5 V) ve en yavaş eğimin (2 µs) aynı anda seçilmesidir.
- **Kablo etkisi** modelde ayrıca yoktur (V3).
- **Doğrusal rampa** varsayımı kullanılır (V1).
- **TX köşe eşleşmesi:** X_line hesabında T_r ve T_f'nin aynı köşeden geldiği varsayılır. Yükselen ve düşen eğimlerin bağımsız uçlarda olabileceği bir driver için X_line penceresi ±0.1·|T_r,MAX − T_f,MIN| kadar genişler.

---

## 12. Garanti edilen değerler ve varsayımlar

| Değer | Durum |
|---|---|
| Bit hızları, seviyeler, 4 bit gap, RZ formatı | **Kaynakla doğrulandı** [R2], [R6] s. 10–11 |
| Y ±2.5 %, X ±5 %, rise/fall 1.5 ±0.5 ve 10 ±5 µs | **Kaynakla doğrulandı** [R6] s. 12; eğimler [R4] ile aynı |
| X ve Y ölçüm referansı | **Kaynakla doğrulandı** [R6] s. 12 şekli (vektör koordinatları, §3.3): rampa başından rampa başına. %10–%90 yalnız rise/fall time için. RX "ARINC 429 Standart" (c_r = 0, c_f = 1) ve TX X_line bu tanımı kullanır. |
| HI-8591: V1_MAX 6.5 V, VN_MIN 2.5 V, nominal 6.0 V ve 3.3 V, t_P TYP 600 / MAX 1000 ns, t_rr/t_fr 15/50 ns, VCC ±10 %, VOH/VOL | **Datasheet garantisi / tipik** [R3] |
| HI-8591: V1_MIN 5.5 V, VN_MAX 4.0 V | **Varsayım** (datasheet yalnız "just below 6.5 V" ve "just above 2.5 V" der) |
| HI-8591: t_P MIN = 0, t_rr/t_fr MIN = 0 | **Fiziksel alt sınır** (datasheet'te "–") |
| HI-8591 t_P'nin "eşik anı → çıkış %50" yorumu | **Yorum** ([R3] Figure 3'te yüzde belirtilmemiş) |
| HI-8597: VIL/VIH 0.3/0.7·VDD, Vdiff 9…11 V, eğimler 1/1.5/2 ve 5/10/15 µs, t_P TYP 500 ns (Figure 2, %10'a kadar) | **Datasheet** [R4] |
| HI-8597: t_PLH/t_PHL MIN 200, MAX 1000 ns; asimetri ±150 ns | **Varsayım** (datasheet yalnız TYP 500 ns verir) |
| HI-8597: T_r ve T_f aynı köşeden | **Varsayım** (aynı RC devresi, §11) |
| HI-8585, HI-8592, HS-3182 profilleri | **Doğrulanmadı**; kullanmadan önce ilgili datasheet'lerle karşılaştırılmalı |
| FPGA kenarı 3 ns, LVCMOS33 eşikleri | [R5] eşikleri; kenar süresi **varsayım** |
| ε = %5, glitch oranları, ±50 ppm | **Tasarım / test tercihi** |

---

## 13. Revizyon geçmişi

| # | Yer | Değişiklik |
|---|---|---|
| 1 | `txcfg.py`, TX tek bit dalga formu | t_plhx [R4] Figure 2'ye göre VDIFF'in **%10** noktasına kadar ölçülür: `ton_10 = max(t_PLH, 0.1·T_r)`, `toff_10 = ton_10 + P_line`. |
| 2 | `txcfg.py`, düz bölge formülleri | `P − 0.9·T_r − 0.1·T_f` ve `N − 0.9·T_f − 0.1·T_r` (%10 noktası tanımına uygun). |
| 3 | `model.py`, RX X referansı (önceki sürüm) | X yanlışlıkla geçişlerin %10 noktaları arasına alınmıştı (c_r = 0.1, c_f = 0.9, seçenek adı "ARINC (%10 → %10)"). |
| 4 | `model.py`, `formulas.py`, `txcfg.py`, `charts.py`, `dialogs.py` (bu sürüm) | [R6] s. 12 şekli vektör koordinatlarıyla yeniden incelendi: %10–%90 yalnız rise/fall time içindir; X ve Y rampa başlarından ölçülür. RX referansı **c_r = 0, c_f = 1** yapıldı ve seçeneğin adı **"ARINC 429 Standart"** oldu (eski adlar otomatik çevrilir). TX'e **X_line = P_line + 0.1·(T_r − T_f)** eklendi; ARINC ½ bit kontrolü ve TX grafiği X_line kullanır. 50 MHz preset'leri yeniden hesaplandı: HS GF / Min P / Max P **20 / 81 / 408**, Null err **9**; LS **245 / 980 / 2915**, err **98 / 106** (Min/Max Bit ve Gap değişmedi). Doküman makale yapısında yeniden yazıldı; Şekil 1 (ölçüm tanımları) eklendi. |

---

## 14. Yeniden üretim

```
py tools/elec_doc/gen_figures.py
```

Komut `fig/*.png` ve `sayilar.md` dosyalarını uygulamanın güncel hesap koduyla yeniden üretir. Formül değişikliği clock değerlerini de değiştiriyorsa ayrıca:
- `py vhdl/scripts/gen_axil_spec.py` ile `arinc429_ip.vhd` preset'leri yeniden üretilir,
- `a429_presets_pkg.vhd` 50 MHz sabitleri güncellenir,
- Python, xsim/GHDL ve formal testleri yeniden çalıştırılır.
