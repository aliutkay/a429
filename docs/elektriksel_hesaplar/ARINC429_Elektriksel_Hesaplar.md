# A429 Tool: ARINC 429 Elektriksel Zamanlama Hesapları

**Teknik doküman · Kapsam:** `a429/model.py` (RX), `a429/txcfg.py` (TX), `a429/formulas.py` (formül gösterimi)
**Şekiller ve sayısal tablolar:** `tools/elec_doc/gen_figures.py` ile uygulamanın kendi hesap motorundan üretilir ([sayilar.md](sayilar.md)).

---

## Özet

A429 Tool, ARINC 429 hattındaki **analog** dalga formunu (±10 V, eğimli kenarlar, toleranslı süreler) FPGA içindeki **dijital** sayaç değerlerine çevirir.
- **RX tarafında** alıcı entegre (HI-8591) hattı lojik seviyeye çevirir. FPGA'da görülen Pulse, Bit ve Null sürelerinin olası en kısa ve en uzun değerleri hesaplanır. Bu sınırlar clock sayısına yuvarlanır ve `CUST_MIN/MAX_*` register'larına (ve HS/LS preset'lerine) yazılır.
- **TX tarafında** FPGA'nın ürettiği clock sayısı, line driver (HI-8597) gecikmeleri ve eğimleriyle birlikte hatta hangi süreye dönüşüyor hesaplanır. Bu süre ARINC 429 limitleriyle karşılaştırılır.

Bu dokümanda her hesabın **neden gerektiği**, **hangi kaynağa dayandığı**, **hangi formülle** yapıldığı ve 50 MHz için **sayısal çözümü** adım adım verilir. Her değer, bir datasheet'te **garanti edilmiş** veya **mühendislik varsayımı** olarak açıkça işaretlenmiştir (§9).

---

## 1. Kaynaklar

| Kod | Belge | Kullanıldığı yer |
|---|---|---|
| **[R1]** | ARINC Specification 429 Part 1, *Mark 33 Digital Information Transfer System (DITS)*, Aeronautical Radio Inc. Ücretli ve telif korumalı bir standarttır. Bu çalışmada aslına erişilemedi; değerleri [R6] ve [R2]'den alındı. | Protokolün birincil kaynağı |
| **[R2]** | AIM GmbH, *Arinc 429 C/C++ based API – Programmer's Guide*, V9.8.0, Haziran 2022, AIM No. 60-12900-37-9.8.0. Bölüm 1.2 (s. 2) ve 1.3 (s. 3–5). | Hız, seviye, RZ formatı, word gap, bit sırası |
| **[R3]** | Holt Integrated Circuits, *HI-8591 ARINC 429 Line Receiver*, DS8591 Rev. H, 03/2013. | Alıcı eşikleri, gecikmeler, VCC, VOH/VOL |
| **[R4]** | Holt Integrated Circuits, *HI-8597 3.3V Single-Rail ARINC 429 Differential Line Driver*, DS8597 Rev. F, 07/2013. Değerler Rev. K (02/2017) ile karşılaştırıldı; aynıdır. | Driver gecikmeleri, eğimler, Vdiff, VIH/VIL |
| **[R5]** | JEDEC JESD8C.01, LVTTL/LVCMOS 3.3 V arayüz standardı: VIL ≤ 0.8 V, VIH ≥ 2.0 V, VOH ≥ 2.4 V, VOL ≤ 0.4 V. | FPGA giriş/çıkış eşikleri |
| **[R6]** | AIM GmbH, *ARINC429 Specification Tutorial*, v2.1, Kasım 2010 (ilk sürüm Temmuz 2001). [R1] Part 1'i özetler. "Cable Characteristics" (s. 10), "Transmission Characteristics" (s. 11), "Waveform Parameters" (s. 12). | X, Y, rise/fall toleransları ve ölçüm şekli; empedanslar |

### 1.1 Kaynaklardan doğrulanan ARINC 429 değerleri ([R2], s. 2–3)

| Parametre | Değer | Kaynak ifadesi |
|---|---|---|
| Low Speed (LS) | 12.5 kHz; izinli aralık 12…14.5 kHz | "Low speed operation is stated at 12.5 kHz, with an actual allowable range of 12 to 14.5 kHz" |
| High Speed (HS) | 100 kHz ±1 % | "High speed operation is 100 kHz +/- 1% allowed" |
| Kodlama | Bipolar Return-to-Zero; HIGH / NULL / LOW | Bit, ilk yarı periyotta HIGH veya LOW, ikinci yarıda NULL |
| Verici çıkışı | HIGH +10 V ±1 V · NULL 0 V ±0.5 V · LOW −10 V ±1 V | "TRANSMIT" tablosu |
| Alıcı girişi | HIGH +6.5…13 V · NULL +2.5…−2.5 V · LOW −6.5…−13 V | "RECEIVE" tablosu |
| Word Gap | En az 4 bit süresi NULL | "separated by at least 4 bit times of null" |
| Bit sırası | Label MSB önce; kalan 24 bit LSB önce | s. 4, Figure 4 |

### 1.2 Dalga formu zaman parametreleri ([R6], s. 12, "Waveform Parameters")

| Parametre | High Speed | Low Speed |
|---|---|---|
| Bit Rate | 100 kbps ±1 % | 12 – 14.5 kbps ±1 % |
| 1 bit time (Y) | 10 µs ±2.5 % | (1/Bit rate) µs ±2.5 % |
| ½ bit time (X) | 5 µs ±5 % | (1 bit time/2) ±5 % |
| Rise Time | 1.5 µs ±0.5 µs | 10 µs ±5 µs |
| Fall Time | 1.5 µs ±0.5 µs | 10 µs ±5 µs |

Uygulamanın `SpecProfile` değerleri bu tabloyla birebir aynıdır. [R4] HI-8597 eğimleri (HS 1.0 / 1.5 / 2.0 µs, LS 5 / 10 / 15 µs) de aynı aralıklardır.

**Ölçüm noktaları ([R6] s. 12 şekli).** Rise Time, dalga formunun %10 ve %90 seviyeleri arasında gösterilir; Fall Time da %90 ve %10 seviyeleri arasında.
- **½ bit time (X):** rise-time aralığının başladığı noktadan fall-time aralığının başladığı noktaya kadar çizilir. Yani yükselen geçişin %10 noktasından düşen geçişin %10 noktasına (seviyenin %90'ı) kadardır.
- **1 bit time (Y):** aynı yükselen noktadan bir sonraki bitin başlangıcına kadardır.

**Diğer değerler ([R6] s. 10):**
- Kablo 78 Ω blendajlı bükümlü çift.
- Verici çıkış empedansı 75 Ω ±5 Ω (A ve B hatlarına eşit bölünmüş). HI-8597'de her pinde 37.5 Ω seri direnç vardır; Rev. K'da 35…40 Ω. Toplam 70…80 Ω eder ve bu şartı sağlar [R4].
- Alıcı giriş empedansı en az 8 kΩ.
- Bir hatta en fazla 20 alıcı.

> [R6] bir satıcı özetidir. Projede ARINC 429P1'in lisanslı bir kopyası varsa tablo ve şekil oradan da teyit edilebilir. Uygulamada bu değerlerin hepsi Profil tablosundan değiştirilebilir.

---

## 2. Neden bu hesaplar gerekli?

![Şekil 1](fig/f1_dalga_formu.png)

FPGA hattı görmez; alıcı entegrenin lojik çıkışını görür. Bu çıkıştaki darbe, hattaki X süresinin birebir kopyası değildir. Aradaki fark dört etkiden gelir:

1. **Eğim ve eşik etkisi.** Hat 0 V'tan 10 V'a anında çıkmaz; rampa yapar (1.5 µs). Alıcı ise rampanın başında değil, kendi eşiğini (V1 ≈ 6 V) geçtiğinde "ONE" der. Darbe sona doğru da benzer şekilde, null eşiği (VN ≈ 3.3 V) geçildiğinde biter. Bu yüzden alıcının gördüğü darbe başta kısalır, sonda uzar.
2. **Alıcı gecikmeleri.** HI-8591 bir kenarı 0…1000 ns geç iletir [R3]. Yükselen ve düşen kenar gecikmeleri birbirinden bağımsızdır; bu da darbeyi kısaltabilir veya uzatabilir.
3. **FPGA giriş eşiği.** Alıcı çıkışının 0→VCC geçişi sonlu sürer. FPGA kenarı VIL…VIH arasında bir noktada algılar.
4. **Clock kuantalaması.** FPGA süreyi ancak tam clock sayısı olarak ölçer. Sistem saati de ±ppm toleranslıdır.

Bu etkiler göz ardı edilirse iki hata türü oluşur:
- **Sınır çok dar seçilirse** standarda uygun bir verici reddedilir (yanlış hata).
- **Sınır çok geniş seçilirse** bozuk bir sinyal kabul edilir (kaçırılan hata).

Bu yüzden uygulama her süre için en kötü durum (worst-case) penceresi **[MIN, MAX]** hesaplar:
- **Pmin senaryosu:** bütün etkiler darbeyi kısaltacak yönde seçilir.
- **Pmax senaryosu:** bütün etkiler darbeyi uzatacak yönde seçilir.
- **NOM:** tipik değerlerin sonucudur.

---

## 3. Giriş parametreleri ve kaynakları

### 3.1 ARINC profili (`SpecProfile`)

| Sembol | Anlam | HS | LS 12.5k | LS 12–14.5k | Kaynak |
|---|---|---|---|---|---|
| R_MIN / R_NOM / R_MAX | Bit hızı (kbps) | 100 / 100 / 100 | 12.5 / 12.5 / 12.5 | 12 / 12.5 / 14.5 | [R2], [R6] |
| δ_bit | Y toleransı | 0.025 | 0.025 | 0.025 | [R6] s. 12 |
| δ_½ | X toleransı | 0.05 | 0.05 | 0.05 | [R6] s. 12 |
| t_r, t_f (nom ± tol) | 10→90 % eğim (µs) | 1.5 ± 0.5 | 10 ± 5 | 10 ± 5 | [R6] s. 12, [R4] |
| A_MIN … A_MAX | Alıcı girişindeki genlik (V) | 6.5 … 13 | 6.5 … 13 | 6.5 … 13 | [R2] "RECEIVE", [R3] VDIN |
| k | 10→90 % aralığı / tam rampa | 0.8 | 0.8 | 0.8 | Tanım |

**k = 0.8 neden?** Rise time, rampanın %10'u ile %90'ı arasında ölçülür. Doğrusal bir rampada bu, toplam rampa süresinin %80'idir. Bu yüzden tam rampa süresi **T = t / 0.8** olur. Örneğin HS nominal için 1.5 / 0.8 = 1.875 µs.

**±1 % hız toleransı neden ayrıca eklenmiyor?** HS'te R = 100 kHz ±1 % iken bit süresi 9.90…10.10 µs olur. Bu aralık, Y için kullanılan ±2.5 % penceresinin (9.75…10.25 µs) tamamen içinde kalır.

LS'te durum aynıdır. [R6]'ya göre hız aralığı 12…14.5 kbps ±1 %, yani 11.88…14.645 kbps'tir. Bu hızlara karşılık gelen bit süreleri 68.28…84.18 µs'dir. Uygulamanın 12–14.5k penceresi ise 67.24…85.42 µs'dir ve bu aralığı kapsar.

### 3.2 Alıcı entegre: HI-8591 (`ICParams`)

| Sembol | MIN | NOM | MAX | Kaynak / durum |
|---|---|---|---|---|
| V1, One/Zero eşiği (V) | 5.5 | 6.0 | **6.5** | NOM 6.0 V: [R3] s. 2, "nominal settings correspond to a One/Zero amplitude of 6.0V". MAX 6.5 V: [R3] s. 1, "just below the standard 6.5 volt minimum ARINC data threshold" ve VDIN MIN = 6.5 V (garanti). **MIN 5.5 V datasheet'te yoktur; varsayımdır.** |
| VN, Null eşiği (V) | **2.5** | 3.3 | 4.0 | NOM 3.3 V: [R3] s. 2. MIN 2.5 V: "just above the standard 2.5 volt maximum ARINC null threshold" ve VNIN MAX = 2.5 V (garanti). **MAX 4.0 V varsayımdır.** |
| t_PLH, t_PHL (ns) | 0 | 600 | **1000** | [R3] s. 4: VCC = 3.3 V ±10 % için TYP 600, MAX 1000 (5 V için 900). MIN datasheet'te "–" (verilmemiş); fiziksel alt sınır olarak 0 alınır. |
| t_rr, t_fr (ns) | 0 | 15 | **50** | [R3] s. 4, Receiver output transition times (10–90 %, C_L = 50 pF) |
| VCC (V) | 2.97 | 3.3 | 3.63 | [R3] "3.3V ± 10%" |
| VOH_MIN / VOL_MAX (V) | 2.4 / 0.4 | | | [R3] VOH2 / VOL2 (VCC 3.3 V, 1.5 mA) |

**Garanti edilen tutarlılık:** [R3] histerezisin "at least 2 volt" olduğunu söyler. Varsayılan köşelerde V1 − VN farkı Pmin'de 6.5 − 4.0 = 2.5 V, Pmax'ta 5.5 − 2.5 = 3.0 V'tur. İkisi de 2 V'tan büyüktür, yani varsayımlar datasheet ile çelişmez.

### 3.3 X'in ölçüm referansı (`half_ref`)

ARINC'te X, darbenin "yüksek" süresidir. Ölçümün kenarın hangi noktasından yapıldığı, eşik etkisi formüllerindeki c sabitlerini belirler.
- **c_r:** X'in başladığı noktanın, yükselen rampa üzerindeki oranı.
- **c_f:** X'in bittiği noktanın, düşen geçişteki seviyesi (A'ya oranı).

| Seçenek | X'in başlangıcı | X'in bitişi | c_r | c_f |
|---|---|---|---|---|
| **ARINC (%10 → %10)**, varsayılan | yükselen geçişin %10 noktası | düşen geçişin %10 noktası (seviyenin %90'ı) | 0.1 | 0.9 |
| %50 – %50 | yükselen kenarın %50 noktası | düşen kenarın %50 noktası | 0.5 | 0.5 |

Varsayılan seçenek [R6] s. 12 şeklinin birebir karşılığıdır (§1.2). TX hesabı da (§5) aynı %10 tanımını kullanır. Böylece RX ve TX tarafında X aynı noktalardan ölçülür.

> Eski sürümlerdeki "ARINC (Rise → Fall başlangıcı)" seçeneği X'i rampanın en başından (%0) ölçüyordu (c_r = 0, c_f = 1). Bu seçenekle kaydedilmiş proje dosyaları açıldığında yeni %10 seçeneğine çevrilir. İki tanım arasındaki fark (0.1·|t_r − t_f|/k) yalnız eğimler eşit değilken ortaya çıkar.

---

## 4. RX hesabı, adım adım

Referans çalışma noktası: **HS, 50 MHz, ±50 ppm, ε = %5, HI-8591, FPGA LVCMOS33.** Bütün sayılar uygulamanın çıktısıdır ([sayilar.md](sayilar.md)) ve aşağıda elle tekrar hesaplanmıştır.

### Adım 1: Bit ve ½ bit sınırları

$$T_{bit,MIN}=\frac{1000}{R_{MAX}}(1-\delta_{bit}),\quad T_{bit,NOM}=\frac{1000}{R_{NOM}},\quad T_{bit,MAX}=\frac{1000}{R_{MIN}}(1+\delta_{bit})$$

$$T_{½,MIN}=\frac{1000}{2R_{MAX}}(1-\delta_{½}),\quad T_{½,NOM}=\frac{T_{bit,NOM}}{2},\quad T_{½,MAX}=\frac{1000}{2R_{MIN}}(1+\delta_{½})$$

Neden en hızlı hız MIN'e, en yavaş hız MAX'a yazılıyor? LS profilinde (12…14.5 kbps) alıcı, aralıktaki her hızı kabul etmek zorundadır. Bu yüzden pencere, en kısa ve en uzun olası bitleri kapsayacak şekilde açılır.

| | MIN | NOM | MAX |
|---|---|---|---|
| HS T_bit | 1000/100·0.975 = **9.75** | **10** | 1000/100·1.025 = **10.25** µs |
| HS T_½ | 5·0.95 = **4.75** | **5** | 5·1.05 = **5.25** µs |
| LS 12–14.5k T_bit | 1000/14.5·0.975 = **67.241** | **80** | 1000/12·1.025 = **85.417** µs |

### Adım 2: Eşik etkisi (E_r, E_f)

Rampa doğrusaldır: t = 0 anında 0 V'tan başlar ve T_r = t_r/k süre sonunda A'ya ulaşır. Alıcının "ONE" dediği an, giriş V1'i geçtiği andır:

$$t_{on}=\frac{V_1}{A}\cdot\frac{t_r}{k}$$

**Yükselen kenar.** X, yükselen geçişin %10 noktasında başlar, yani c_r·T_r anında. Alıcı darbeyi bu noktadan (V1/A − c_r)·T_r kadar sonra görür; darbe bu kadar kısalır.

**Düşen kenar.** X, düşen geçişin c_f seviyesinde (%90) biter. Düşen rampa bu noktadan (1 − c_f)·T_f önce başlar. Giriş VN'nin altına, rampa başından (1 − VN/A)·T_f sonra iner. Bu, X'in bitişinden (c_f − VN/A)·T_f sonrasıdır; darbe bu kadar uzar.

Genel hâl:

$$x=\frac{V_1}{A}-c_r,\qquad E_r=-x\frac{t_r}{k};\qquad y=c_f-\frac{V_N}{A},\qquad E_f=y\frac{t_f}{k}$$

**En kötü köşelerin seçimi.**
- **Pmin:** −x·t_r en küçük olmalıdır. Bu, x en büyükken olur: x₁ = V1_MAX / A_MIN − c_r. y en küçük olmalıdır: y₁ = c_f − VN_MAX / A_MIN. Eğim için t_MIN ve t_MAX ikisi de denenir ve küçük olan alınır (`min(...)`). Böylece x veya y'nin işareti ne olursa olsun doğru uç seçilir.
- **Pmax:** simetrik olarak x₂ = V1_MIN / A_MAX − c_r ve y₂ = c_f − VN_MIN / A_MAX kullanılır; büyük olan uç alınır.
- **NOM:** A = 10 V kullanılır ([R3] VDIN TYP): x_N = V1_NOM/10 − c_r, y_N = c_f − VN_NOM/10.

Şekil 2'de bu üç durum görülür: giriş rampası, eşikleri kestiği noktalar ve FPGA'da görülen darbe.

![Şekil 2](fig/f2_rx_esik_hs.png)

**HS sayısal çözüm (c_r = 0.1, c_f = 0.9):**

| | Pmin | NOM | Pmax |
|---|---|---|---|
| x | 6.5/6.5 − 0.1 = 0.90000 | 6.0/10 − 0.1 = 0.5 | 5.5/13 − 0.1 = 0.32308 |
| E_r | min(−0.9·1.0/0.8, −0.9·2.0/0.8) = **−2.25000** | −0.5·1.5/0.8 = **−0.93750** | max(−0.32308·1.0/0.8, −0.32308·2.0/0.8) = **−0.40385** µs |
| y | 0.9 − 4.0/6.5 = 0.28462 | 0.9 − 3.3/10 = 0.57 | 0.9 − 2.5/13 = 0.70769 |
| E_f | min(0.28462·1.0/0.8, 0.28462·2.0/0.8) = **0.35577** | 0.57·1.5/0.8 = **1.06875** | max(0.70769·1.0/0.8, 0.70769·2.0/0.8) = **1.76923** µs |

Pmin köşesinde V1_MAX = A_MIN = 6.5 V'tur. Bu, alıcının darbeyi ancak rampanın tepesinde tanıdığı sınır durumdur. ARINC ve HI-8591 ikisi de bu noktayı (6.5 V) garanti eder. Bu yüzden Pmin bu sınırın ötesine geçemez.

LS 12.5k'de aynı formül E_r = −16.875 / −6.250 / −2.019 µs ve E_f = 1.779 / 7.125 / 13.269 µs verir (Şekil 3).

![Şekil 3](fig/f3_rx_esik_ls.png)

### Adım 3: FPGA giriş eşiğinin oranı

Alıcı çıkışı 0'dan VCC'ye salınır. FPGA, VIL_MAX ile VIH_MIN arasında bir noktada kenarı algılar. Eşiğin salınıma oranı:

$$v_{low}=\frac{V_{IL}}{V_{CC,MAX}},\qquad v_{NOM}=\frac{V_{IL}+V_{IH}}{2V_{CC,NOM}},\qquad v_{high}=\frac{V_{IH}}{V_{CC,MIN}}$$

LVCMOS33 [R5] için: v_low = 0.8/3.63 = **0.22039**, v_NOM = 1.4/3.3 = **0.42424**, v_high = 2.0/2.97 = **0.67340**.

Pmin'de **aynı** fiziksel eşik (v_high) her iki kenarda kullanılır: yükselen kenar geç, düşen kenar erken algılanır. Pmax'ta v_low kullanılır.

### Adım 4: Alıcı + FPGA kenar gecikmesi (D_r, D_f)

[R3] Figure 3, t_PLHR/t_PHLR'yi diferansiyel giriş kenarından çıkış kenarına kadar tanımlar. Şekilde yüzde değeri yoktur; işaretler kenar ortasındadır. Model bunu şöyle yorumlar: gecikme **komparatörün eşik geçiş anından** çıkışın **%50** noktasına kadardır.

Yorumun gerekçesi şudur: datasheet test koşulunda giriş eğimi verilmemiştir. Giriş eğimine bağlı olmayan tek anlamlı başlangıç noktası, komparatörün tetiklendiği andır. Girişin eğime bağlı kısmı zaten Adım 2'de hesaplandı.

Çıkış 10→90 % sürede (t_rr veya t_fr) doğrusal geçer; tam rampa t/0.8'dir. FPGA eşiği v, %50 noktasından (v − 0.5)·t/0.8 kadar sonra (yükselen) veya önce yer alır. Ayrıca çıkış rampası, eşik anından önce başlayamaz (nedensellik). Bu yüzden %50 noktası en erken ½·t/0.8 anında olabilir:

$$G_r(t_P,t,v)=\max\!\left(t_P,\frac{0.5\,t}{0.8}\right)+\frac{(v-0.5)\,t}{0.8},\qquad G_f(t_P,t,v)=\max\!\left(t_P,\frac{0.5\,t}{0.8}\right)+\frac{(0.5-v)\,t}{0.8}\quad[\text{ns}]$$

G, t'ye göre parça parça doğrusal ve **konvekstir** (Şekil 4). Bu yüzden:
- Maksimumu aralığın uçlarındadır.
- Minimumu uçlarda veya kırılma noktası t = 1.6·t_P'dedir (½·t/0.8 = t_P).

Kod bu noktaları açıkça dener (`edge_delays`, `_median`).

![Şekil 4](fig/f4_kenar_gecikmesi.png)

Seçim kuralı: Pmin için D_r büyük, D_f küçük alınır; Pmax için tersi.

| | Pmin | NOM | Pmax |
|---|---|---|---|
| D_r | max_t G_r(1000, t, 0.6734); t = 50 ns: 1000 + 0.1734·62.5 = **1.01084 µs** | G_r(600, 15, 0.42424) = 600 − 1.42 = **0.59858 µs** | min_t G_r(0, t, 0.2204); t = 0: **0 µs** |
| D_f | min_t G_f(0, t, 0.6734); t = 0: **0 µs** | 600 + 1.42 = **0.60142 µs** | max_t G_f(1000, t, 0.2204); t = 50 ns: 1000 + 0.2796·62.5 = **1.01748 µs** |

Gecikmeler hıza bağlı değildir; bu yüzden HS ve LS için aynıdır.

### Adım 5: FPGA'da görülen Pulse, Bit ve Null

$$P = T_{½}+E_r+E_f+D_f-D_r,\qquad B=T_{bit},\qquad N_{MIN}=\max(0,B_{MIN}-P_{MAX}),\ N_{NOM}=B_{NOM}-P_{NOM},\ N_{MAX}=B_{MAX}-P_{MIN}$$

Bit süresi gecikmelerden etkilenmez: ardışık iki yükselen kenar aynı gecikmeyle kayar. Null penceresi, bit ve pulse sınırlarının en kötü birleşiminden çıkarılır; bu muhafazakâr bir seçimdir.

![Şekil 5](fig/f5_pulse_butcesi_hs.png)

| HS | Pmin | NOM | Pmax |
|---|---|---|---|
| P | 4.75 − 2.25 + 0.35577 + 0 − 1.01084 = **1.84493** | 5 − 0.9375 + 1.06875 + 0.60142 − 0.59858 = **5.13409** | 5.25 − 0.40385 + 1.76923 + 1.01748 − 0 = **7.63286** µs |
| B | **9.75** | **10** | **10.25** µs |
| N | 9.75 − 7.63286 = **2.11714** | 10 − 5.13409 = **4.86591** | 10.25 − 1.84493 = **8.40507** µs |

![Şekil 6](fig/f6_pulse_butcesi_ls.png)

LS 12.5k:
- P_MIN = 38 − 16.875 + 1.77885 + 0 − 1.01084 = **21.89301 µs**
- P_NOM = **40.87784 µs**
- P_MAX = 42 − 2.01923 + 13.26923 + 1.01748 − 0 = **54.26748 µs**
- N = **23.73252 / 39.12216 / 60.10699 µs**

### Adım 6: Test toleransı ve clock kuantalaması

Ölçüm penceresine ε kadar güvenlik payı eklenir. Ardından saat toleransı da en kötü yönde hesaba katılarak clock sayısına çevrilir:

$$f_{lo}=f\left(1-\frac{ppm}{10^6}\right),\quad f_{hi}=f\left(1+\frac{ppm}{10^6}\right)$$

$$C_{MIN}=\left\lfloor X_{MIN}(1-\varepsilon)\cdot f_{lo}\right\rfloor,\qquad C_{MAX}=\left\lceil X_{MAX}(1+\varepsilon)\cdot f_{hi}\right\rceil$$

Neden **floor ve f_lo** MIN için kullanılıyor? Saat yavaşsa aynı süre daha az clock ile sayılır. Aşağı yuvarlamak da pencereyi genişletir; böylece sınırdaki geçerli bir darbe asla reddedilmez. MAX için tersi geçerlidir. f_lo = 49.9975 MHz, f_hi = 50.0025 MHz.

| HS | µs (ε dahil) | × f | clk |
|---|---|---|---|
| Min Pulse | 1.84493·0.95 = 1.75268 | ×49.9975 = 87.63 | **87** |
| Max Pulse | 7.63286·1.05 = 8.01450 | ×50.0025 = 400.75 | **401** |
| Min Bit | 9.75·0.95 = 9.2625 | ×49.9975 = 463.10 | **463** |
| Max Bit | 10.25·1.05 = 10.7625 | ×50.0025 = 538.15 | **539** |
| Min Null | 2.11714·0.95 = 2.01128 | ×49.9975 = 100.56 | **100** |
| Max Null | 8.40507·1.05 = 8.82532 | ×50.0025 = 441.29 | **442** |

LS 12.5k: 1039 / 2850 / 3704 / 4306 / 1127 / 3156 clk. Bu değerler `a429_presets_pkg.vhd`'deki 50 MHz preset sabitleriyle aynıdır.

![Şekil 7](fig/f7_pencereler_hs.png)
![Şekil 8](fig/f8_pencereler_ls.png)

### Adım 7: Türetilen limitler

| Değer | Formül | HS | LS 12.5k |
|---|---|---|---|
| Word Gap referansı | C_gap = 4·C_bit,MIN | 4·463 = **1852** | **14816** |
| Glitch Filter Size | max(1, ⌊C_ref·r⌋), C_ref = Min Pulse, r = 0.25 | ⌊87·0.25⌋ = **21** | **259** |
| Pulse Glitch Error | ⌊C_P,ref·0.10⌋ | ⌊87·0.1⌋ = **8** | **103** |
| Null Glitch Error | ⌊C_N,ref·0.10⌋ | ⌊100·0.1⌋ = **10** | **112** |
| Gap Glitch Error | ⌊C_gap·0.10⌋ | **185** | **1481** |

**Word Gap referansı neden 4·Min Bit?** [R2]'ye göre word'ler arasında en az 4 bit süresi NULL bulunur. Bir word içindeki iki bit arasındaki null en fazla N_MAX'tır (HS'te 442 clk ≈ 0.88 bit). Gap ise 4 bitten uzundur. 4·C_bit,MIN eşiği bu iki durumu güvenle ayırır: word içi null eşiğe hiç ulaşamaz, gerçek bir gap ise eşiği her zaman aşar.

Glitch filtresi ve glitch hata oranları (0.25 ve 0.10) **tasarım tercihidir**; bir standarttan gelmez. Filtre boyutunun Min Pulse ve Min Null'dan küçük olduğu `checks` listesinde denetlenir.

### Adım 8: Otomatik tutarlılık kontrolleri (`compute().checks`)

- V1_MAX ≤ A_MIN: alıcı, en zayıf geçerli sinyali tanıyabilmelidir.
- VN_MAX < V1_MIN: eşikler çakışmamalıdır.
- Pulse tepesinde düz bölge vardır: T_½,MIN − (1 − c_r)·t_r,MAX/k − (1 − c_f)·t_f,MAX/k > 0. Yani yükselen rampa, düşen rampa başlamadan tamamlanır. HS: 4.75 − 0.9·2.5 − 0.1·2.5 = 2.25 µs > 0 ✓.
- Min Pulse > 0.
- Glitch filtresi < Min Pulse ve < Min Null.
- Max Pulse < Min Bit.
- VOH_MIN ≥ VIH ve VOL_MAX ≤ VIL: alıcı FPGA'yı doğru seviyede sürer. 2.4 ≥ 2.0 ve 0.4 ≤ 0.8 sağlanır.
- Bütün MIN ≤ NOM ≤ MAX sıralamaları ve register bit genişlikleri doğrudur.

Varsayılan HS ve LS profillerinin hepsinde kontroller geçer.

---

## 5. TX hesabı, adım adım

![Şekil 9](fig/f9_tx_hs.png)

### Adım 1: Clock sayıları

$$C_{bit}=\max(2,\mathrm{round}(T_{bit,NOM}\,f)),\quad C_{pulse}=\mathrm{round}(T_{½,NOM}\,f),\quad C_{null}=C_{bit}-C_{pulse},\quad C_{gap}=4\,C_{bit}$$

- HS: 500 / 250 / 250, gap 2000 clk.
- LS: 4000 / 2000 / 2000, gap 16000 clk.

"Gecikme telafisi" seçeneği açıksa pulse, t_PHL − t_PLH (nominal) kadar kısaltılır. "Gap marjı" açıksa gap ⌈4·T_bit·f_hi⌉ olur.

> RTL notu: `a429_tx_transmitter`, 32. bitin NULL süresinden sonra gap_dur kadar ek NULL üretir. Hattaki toplam NULL bu yüzden C_null + C_gap'tir (HS: 45 µs). Bu, [R2]'deki "en az 4 bit" şartını aşar.

### Adım 2: Hattaki süre

FPGA çıkışı f_lo…f_hi aralığındaki saatle sayıldığından süresi şöyledir:

$$P_{FPGA}=\left(\frac{C}{f_{hi}},\frac{C}{f},\frac{C}{f_{lo}}\right)$$

Hattaki darbe süresi:

$$P_{line}=P_{FPGA}+\Delta_{thr}+\Delta_{drv}$$

- **Δ_thr, FPGA kenarı ile driver eşiği arasındaki kayma.** HI-8597, TX1IN'i VIL = 0.3·VDD ile VIH = 0.7·VDD arasında algılar ([R4] Table 3, VDD = 3.3 V'ta 0.99 V ve 2.31 V). FPGA çıkış kenarı LVCMOS33 için 3 ns (10–90 %) varsayılır:

$$\Delta_{thr}(v)=\frac{(0.5-v)\,t_{f,FPGA}-(v-0.5)\,t_{r,FPGA}}{0.8}$$

  v = 0.7 için −1.5 ns, v = 0.3 için +1.5 ns çıkar. Yani etki nanosaniye mertebesindedir.
- **Δ_drv = t_PHL − t_PLH, driver gecikme asimetrisi.** [R4] Table 5: t_phlx = t_plhx = **500 ns tipik**; MIN ve MAX **verilmemiştir**. Uygulama asimetriyi **±150 ns** varsayar (`skew_max`, mühendislik varsayımı, §9).

**Ölçüm noktası.** [R4] Figure 2, t_plhx'i TX1IN kenarından VDIFF'in **%10** noktasına, t_phlx'i de düşen geçişin %10 noktasına (seviyenin %90'ı) kadar gösterir. Bu yüzden P_line, iki geçişin %10 noktaları arasındaki süredir. Bu tanım, [R6] s. 12'deki X tanımının (geçişlerin %10 noktaları arası) aynısıdır.

| HS | MIN | NOM | MAX |
|---|---|---|---|
| P_FPGA | 250/50.0025 = 4.99975 | 5.00000 | 5.00025 µs |
| Δ_thr | −0.0015 | 0 | +0.0015 µs |
| Δ_drv | −0.150 | 0 | +0.150 µs |
| **P_line** | **4.84825** | **5.00000** | **5.15175 µs** |
| ARINC X penceresi | 4.75 | 5.00 | 5.25 µs (sınırların içinde) |

LS: P_line = 39.8465 / 40 / 40.1535 µs, pencere 38…42 µs (içinde).

### Adım 3: Eğim ve düz bölgeler

HI-8597'nin SLP pini profile göre seçilir: R > 14.5 kbps ise SLP = 1 (1.5 µs), değilse SLP = 0 (10 µs) [R4] Table 1. Tam rampa süreleri T_r = t_r/0.8 ve T_f = t_f/0.8'dir. Rampa %10 noktasından 0.1·T önce başlar ve 0.9·T sonra biter. Buradan:

$$\text{Pulse düz bölgesi}=P_{line}-0.9\,T_r-0.1\,T_f,\qquad \text{Null düz bölgesi}=N_{line}-0.9\,T_f-0.1\,T_r$$

- HS MIN: 4.84825 − (0.9·2.5 + 0.1·2.5) = **2.348 µs > 0** ✓
- LS MIN: **21.10 µs > 0** ✓

Pulse ve null düz bölgelerinin pozitif olması, sinyalin tam genliğe (Vdiff ≥ 9 V) ulaşıp tekrar 0 V'a döndüğünü gösterir.

![Şekil 10](fig/f10_tx_ls.png)

### Adım 4: TX kontrolleri

- FPGA VOH (2.4 V) ≥ driver VIH (2.31 V) ✓ ve FPGA VOL (0.4 V) ≤ driver VIL (0.99 V) ✓.
- Gerçek bit hızı sapması ≤ ±1 %: ±50 ppm → 0.005 % ✓.
- Hattaki Y ve X, ARINC pencerelerinin içindedir ✓.
- Gap ≥ 4·T_bit,MIN: 39.998 ≥ 39.0 µs ✓.
- Driver eğimleri ARINC aralığındadır: 1.0…2.0 ⊂ 1.0…2.0 µs ✓ ve 5…15 ⊂ 5…15 µs ✓.
- Vdiff 9…11 V ([R4] Table 3 = [R2] TRANSMIT) ✓.

### Adım 5: TX → RX uyumu

Şekil 7 ve 8, TX'in ürettiği nominal değerlerin (HS: 250 / 500 / 250 clk) RX kabul pencerelerinin ortasında kaldığını gösterir. Örneğin HS Pulse penceresi 87…401 clk, Null penceresi 100…442 clk'tir. Bu yüzden loopback testi, kenar köşelerinde bile pencere dışına çıkmaz.

---

## 6. Hesap zincirinin özeti

```
ARINC profili ([R2]/[R6]) ─┐
                           ├─► T_bit, T_½, t_r, t_f, A ─► E_r, E_f (eşik) ─┐
HI-8591 ([R3]) ────────────┤                                                ├─► P, B, N (µs) ─► ε, ppm ─► floor/ceil ─► CUST_* / preset (clk)
FPGA I/O ([R5]) ───────────┴─► v ─► D_r, D_f (gecikme) ─────────────────────┘

TX: clk (round) ─► ±ppm ─► + Δ_thr (FPGA→driver eşiği) + Δ_drv (HI-8597 [R4]) ─► hattaki X, Y, gap ─► ARINC limit kontrolü
```

---

## 7. Bu incelemede yapılan düzeltmeler

| # | Yer | Sorun | Düzeltme |
|---|---|---|---|
| 1 | `txcfg.py`, TX tek bit dalga formu (`single`) | Hattaki yükselen kenar zamanı `max(t_PLH, T_r/2)` ile hesaplanıyor ve bu değer %50 noktası kabul ediliyordu. [R4] Figure 2'ye göre t_plhx, VDIFF'in **%10** noktasına kadar ölçülür. Örneğin HS NOM'da %10 noktası 0.50 µs, %50 noktası 1.25 µs'dir; eski grafik 0.94 µs gösteriyordu. | `ton_10 = max(t_PLH, 0.1·T_r)` (nedensellik: rampa giriş kenarından önce başlayamaz), `toff_10 = ton_10 + P_line`. %50 noktaları bilgi olarak `ton_50 = ton_10 + 0.4·T_r` ile hesaplanır. Grafikler (`charts.py`) rampaları %10 noktalarına göre çizer. |
| 2 | `txcfg.py`, düz bölge formülleri | `P − (T_r + T_f)/2` formülü %50–%50 tanımına aitti. Süreler %10 noktaları arasında ölçüldüğü için tutarsızdı. | `P − 0.9·T_r − 0.1·T_f` ve `N − 0.9·T_f − 0.1·T_r`. Varsayılan driver'larda T_r = T_f olduğundan sayısal sonuç değişmez. |
| 3 | `model.py`, RX "ARINC" X referansı | X rampanın en başından (%0) ölçülüyordu (c_r = 0, c_f = 1). [R6] s. 12 şekli X'i geçişlerin %10 noktaları arasında tanımlar. | c_r = 0.1, c_f = 0.9. Seçeneğin adı "ARINC (%10 → %10)" oldu; eski proje dosyalarındaki adlar yeni seçeneğe çevrilir. `_single_bit` (rampa başı `fs`, X başı `hs`), düz bölge kontrolü ve `formulas.py` gösterimi aynı tanıma göre güncellendi. |

**Etki alanı:**
- Düzeltme 1 ve 2 yalnız TX grafiklerini etkiler; TX register ve preset değerleri değişmez.
- Düzeltme 3 RX kabul pencerelerini, eğimler eşit olmayan köşelerde 0.1·|t_r − t_f|/k kadar daraltır. 50 MHz preset değerleri şöyle değişti:

| Preset | Eski | Yeni |
|---|---|---|
| HS Glitch Filter / Min Pulse / Max Pulse | 20 / 81 / 408 | **21 / 87 / 401** |
| HS Null Glitch Error | 9 | **10** |
| LS Glitch Filter / Min Pulse / Max Pulse | 245 / 980 / 2915 | **259 / 1039 / 2850** |
| LS Pulse / Null Glitch Error | 98 / 106 | **103 / 112** |

Min/Max Bit ve Gap değerleri değişmedi.

`arinc429_ip.vhd` (gen_axil_spec.py) ve `a429_presets_pkg.vhd` yeniden üretildi. Şu testler geçti:
- Python 46/46,
- Vivado xsim 23/23,
- GHDL/Icarus test paketi,
- 13 formal ispat.

RX hesabının diğer bütün adımları (köşe seçimleri, gecikme fonksiyonu ve minimum noktası, yuvarlama yönleri) elle yeniden türetildi ve sayısal olarak doğrulandı; başka hata bulunmadı.

---

## 8. Hassasiyet ve sınırlar

- **En baskın etki eşik etkisidir.** HS'te E_r ve E_f toplam ±2 µs'yi aşar; alıcı gecikmesi ±1 µs civarındadır. Pmin'in bu kadar küçük çıkmasının (1.84 µs) nedeni bunlardır: en zayıf geçerli genlik (6.5 V), en yüksek eşik (6.5 V) ve en yavaş eğim (2 µs) aynı anda seçilir.
- **Kablo etkisi** (hat uzunluğu, stub, alıcı sayısı) modelde ayrıca yoktur. [R2] alıcı girişindeki gerilimin bunlara bağlı olduğunu belirtir. Model bu etkiyi A_MIN…A_MAX (6.5…13 V) ve eğim toleransıyla kapsar.
- **Doğrusal rampa** varsayımı kullanılır. Gerçek kenarlar RC benzeri olabilir; 10–90 % tanımı bu farkı sınırlar.

---

## 9. Garanti edilen değerler ve varsayımlar

| Değer | Durum |
|---|---|
| Bit hızları, seviyeler, 4 bit gap, RZ formatı | **Kaynakla doğrulandı** [R2], [R6] s. 10–11 |
| Y ±2.5 %, X ±5 %, rise/fall 1.5 ±0.5 ve 10 ±5 µs | **Kaynakla doğrulandı** [R6] s. 12; eğimler [R4] ile aynıdır. |
| X ölçüm referansı | **Kaynakla doğrulandı** [R6] s. 12 şekli: geçişlerin %10 noktaları arası. RX ("ARINC (%10 → %10)", c_r = 0.1, c_f = 0.9) ve TX hesabı bu tanımı kullanır (§3.3, §5). |
| HI-8591: V1_MAX 6.5 V, VN_MIN 2.5 V, nominal 6.0 V ve 3.3 V, t_P TYP 600 / MAX 1000 ns, t_rr/t_fr 15/50 ns, VCC ±10 %, VOH/VOL | **Datasheet garantisi / tipik** [R3] |
| HI-8591: V1_MIN 5.5 V, VN_MAX 4.0 V | **Varsayım** (datasheet yalnız "just below 6.5 V" ve "just above 2.5 V" der) |
| HI-8591: t_P MIN = 0, t_rr/t_fr MIN = 0 | **Fiziksel alt sınır** (datasheet'te "–") |
| HI-8591 t_P'nin "eşik anı → çıkış %50" yorumu | **Yorum** ([R3] Figure 3'te yüzde belirtilmemiş) |
| HI-8597: VIL/VIH 0.3/0.7·VDD, Vdiff 9…11 V, eğimler 1/1.5/2 ve 5/10/15 µs, t_P TYP 500 ns (Figure 2, %10'a kadar) | **Datasheet** [R4] |
| HI-8597: t_PLH/t_PHL MIN 200, MAX 1000 ns; asimetri ±150 ns | **Varsayım** (datasheet yalnız TYP 500 ns verir) |
| HI-8585, HI-8592, HS-3182 profilleri | **Bu çalışmada doğrulanmadı**; kullanmadan önce ilgili datasheet'lerle karşılaştırılmalı. |
| FPGA kenarı 3 ns, LVCMOS33 eşikleri | [R5] eşikleri; kenar süresi **varsayım** |
| ε = %5, glitch oranları, ±50 ppm | **Tasarım / test tercihi** |

---

## 10. Yeniden üretim

```
py tools/elec_doc/gen_figures.py
```

Komut `fig/*.png` ve `sayilar.md` dosyalarını uygulamanın güncel hesap koduyla yeniden üretir. Bir formül değişirse doküman bu komutla güncellenir. Formül değişikliği clock değerlerini de değiştiriyorsa ayrıca şunlar yapılır:
- `py vhdl/scripts/gen_axil_spec.py` ile preset'leri yeniden üretmek,
- `a429_presets_pkg.vhd` 50 MHz sabitlerini güncellemek,
- testleri yeniden çalıştırmak.
