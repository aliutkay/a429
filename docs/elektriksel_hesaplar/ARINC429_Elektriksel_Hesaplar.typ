// ARINC 429 elektriksel zamanlama raporu — Typst kaynağı
// Derleme: py tools/elec_doc/build_doc.py   (şekiller + veri + PDF)

#let D = json("data/sonuclar.json")
#let title-short = [ARINC 429 Zamanlama Pencerelerinin Elektriksel Modellenmesi]
#let rev = "Rev. 4"
#let rev-date = "30 Kasım 2026"

#set document(title: "ARINC 429 Alıcı ve Verici Zamanlama Pencerelerinin Elektriksel Modellenmesi", keywords: ("ARINC 429", "FPGA", "zamanlama"))
#set page(
  paper: "a4",
  margin: (x: 2.3cm, top: 2.6cm, bottom: 2.4cm),
  header: context {
    if counter(page).get().first() > 1 [
      #set text(8.5pt, fill: luma(90))
      #title-short #h(1fr) A429 Tool · Teknik Rapor · #rev
      #v(-6pt)
      #line(length: 100%, stroke: 0.4pt + luma(150))
    ]
  },
  footer: context [
    #set text(8.5pt, fill: luma(90))
    #h(1fr) #counter(page).display("1 / 1", both: true) #h(1fr)
  ],
)
#set text(font: "New Computer Modern", size: 10.5pt, lang: "tr")
#set par(justify: true, leading: 0.62em, first-line-indent: 0em, spacing: 0.95em)
#set heading(numbering: "1.1")
#show heading.where(level: 1): it => {
  v(1.1em)
  set text(12.5pt, weight: "bold")
  it
  v(0.35em)
}
#show heading.where(level: 2): it => {
  v(0.6em)
  set text(11pt, weight: "bold")
  it
  v(0.2em)
}
#show heading.where(level: 3): it => {
  v(0.3em)
  set text(10.5pt, weight: "bold", style: "italic")
  it
}
#set math.equation(numbering: "(1)", supplement: [Denk.])
#show math.equation.where(block: true): set block(spacing: 1.0em)
#set figure(gap: 0.8em)
#show figure.caption: it => {
  set text(9.5pt)
  set par(justify: true)
  block(width: 100%, inset: (x: 0.6cm))[*#it.supplement #context it.counter.display(it.numbering).* #it.body]
}
#show figure.where(kind: table): set figure(supplement: [Tablo])
#show figure.where(kind: table): set figure.caption(position: top)
#show figure.where(kind: image): set figure(supplement: [Şekil], placement: auto)
#show figure.where(kind: table): set block(breakable: true)
#set table(stroke: none, inset: (x: 5pt, y: 3.6pt))
#show table: set text(9pt)
#set ref(supplement: it => {
  if it.func() == heading { [Bölüm] } else { it.supplement }
})
#show raw: set text(font: "DejaVu Sans Mono", size: 8.6pt)

// ------------------------------------------------------------------ yardımcılar
#let toprule = table.hline(stroke: 0.8pt)
#let midrule = table.hline(stroke: 0.45pt)
#let botrule = table.hline(stroke: 0.8pt)
#let fmt(x, d: 4) = {
  if x == none { [—] } else {
    let s = str(calc.round(x, digits: d))
    if s.starts-with("-") { "−" + s.slice(1) } else { s }
  }
}
#let note(body) = block(
  width: 100%, inset: (x: 10pt, y: 8pt), fill: luma(245),
  stroke: (left: 2pt + rgb("#0072B2")), body,
)

// ------------------------------------------------------------------ başlık bloğu
#align(center)[
  #v(0.4cm)
  #text(8.5pt, tracking: 1.5pt, fill: luma(90))[A429 TOOL · TEKNİK RAPOR]
  #v(0.35cm)
  #text(17pt, weight: "bold")[ARINC 429 Alıcı ve Verici Zamanlama Pencerelerinin \ Elektriksel Modellenmesi ve FPGA Sayaç Değerlerine Dönüştürülmesi]
  #v(0.35cm)
  #text(10pt)[#rev · #rev-date]
  #v(0.1cm)
  #text(9pt, fill: luma(80))[Kapsam: `a429/model.py` (RX), `a429/txcfg.py` (TX), `vhdl/rtl/a429_rx_decoder.vhd`]
]
#v(0.5cm)

#block(width: 100%, inset: (x: 1.2cm))[
  #set par(justify: true)
  #set text(9.8pt)
  #align(center)[*Özet*]
  #v(0.1em)
  ARINC 429 verisi hatta ±10 V genlikli, sonlu eğimli kenarlara ve toleranslı sürelere sahip bipolar RZ bir dalga formu olarak taşınır; FPGA ise bu dalga formunu doğrudan değil, hat alıcı entegresinin ürettiği lojik darbeler üzerinden ve saat çevrimi çözünürlüğünde gözler. Bu raporda, ARINC 429 standardının zaman tanımlarından başlanarak alıcı (RX) decoder'ının Pulse ve Bit süre pencereleri en kötü durum yaklaşımıyla türetilmiş ve `CUST_*` register değerlerine ile 50 MHz donanım preset'lerine dönüştürülmüştür. Model; doğrusal rampa ile alıcı eşiklerinin kesişiminden doğan eşik etkisini, alıcı yayılım gecikmesini, FPGA giriş eşiğinin alıcı çıkış rampası üzerindeki konumunu ve saat kuantalamasını içerir. Decoder'ın Null süresini ayrı bir pencereyle değil, ölçülen Pulse'a bağlı olarak Bit penceresi üzerinden sınırladığı gösterilmiş ve bunun ARINC 429'un bit tanımıyla tutarlı olduğu ortaya konmuştur. Verici (TX) yönünde, line driver datasheet'inin %10 noktalarına dayanan darbe tanımı ARINC 429 Standart ½ bit time tanımına dönüştürülerek hattaki sürelerin standarda uygunluğu doğrulanmıştır. Bütün sayısal sonuçlar uygulamanın hesap motorundan otomatik olarak üretilmekte ve metindeki ara adımlar elle yeniden hesaplanarak doğrulanmaktadır.

  #v(0.3em)
  *Anahtar kelimeler:* ARINC 429, bipolar RZ, ½ bit time, eşik etkisi, HI-8591, HI-8597, en kötü durum analizi, FPGA zamanlama penceresi.
]

#v(0.4cm)
#line(length: 100%, stroke: 0.4pt + luma(150))
#outline(title: [İçindekiler], indent: 1.2em, depth: 2)
#line(length: 100%, stroke: 0.4pt + luma(150))

// ================================================================== SEMBOLLER
#heading(numbering: none)[Semboller]

#figure(
  table(
    columns: (auto, 1fr, auto, auto),
    align: (left, left, left, center),
    toprule,
    table.header([*Sembol*], [*Tanım*], [*Kod adı*], [*Birim*]),
    midrule,
    table.cell(colspan: 4)[_ARINC 429 profili_],
    $R_"MIN", R_"NOM", R_"MAX"$, [Profilin en düşük, nominal ve en yüksek bit hızı], [`rate_*`], [kbps],
    $Y = T_"bit"$, [1 bit time: yükselen rampa başından sonraki bitin rampa başına], [`tbit`], [µs],
    $X = T_(1\/2)$, [½ bit time: yükselen rampa başından düşen rampa başına], [`thalf`], [µs],
    $delta_"bit", delta_(1\/2)$, [$Y$ ve $X$ bağıl toleransları (0.025, 0.05)], [`bit_tol`, `half_tol`], [—],
    $t_r, t_f$, [Rise / Fall Time, %10–%90 aralığı], [`rise`, `fall`], [µs],
    $T_r, T_f$, [Tam rampa süresi (%0–%100), $T = t\/k$], [`Tr`, `Tf`], [µs],
    $k$, [%10–%90 aralığının tam rampaya oranı (0.8)], [`k`], [—],
    $A$, [Alıcı girişindeki diferansiyel genlik], [`amp_*`], [V],
    table.cell(colspan: 4)[_Alıcı (HI-8591) ve FPGA_],
    $V_1, V_N$, [One/Zero (latch set) ve Null (latch reset) eşikleri], [`v_one`, `v_null`], [V],
    $c_r, c_f$, [$X$ başlangıç ve bitiş noktalarının rampa üzerindeki konumu], [`cr`, `cf`], [—],
    $E_r, E_f$, [Yükselen / düşen kenar eşik etkisi], [`redge`, `fedge`], [µs],
    $t_"PLH", t_"PHL"$, [Alıcı yayılım gecikmeleri], [`tplh`, `tphl`], [ns],
    $t_"rr", t_"fr"$, [Alıcı çıkışının %10–%90 geçiş süreleri], [`trr`, `tfr`], [ns],
    $v$, [FPGA giriş eşiğinin alıcı çıkış salınımına oranı], [`fv`], [—],
    $G_r, G_f$, [Eşik anından FPGA algılamasına kenar gecikmesi fonksiyonu], [`_edge`], [ns],
    $D_r, D_f$, [Seçilen köşedeki kenar gecikmeleri], [`drise`, `dfall`], [µs],
    $P, B, N$, [FPGA'da görülen Pulse, Bit ve Null süreleri], [`pulse`, `bit`, `null`], [µs],
    table.cell(colspan: 4)[_Saat ve sayaç_],
    $f, f_"lo", f_"hi"$, [Sistem saati ve ±ppm toleranslı uçları], [`clk_mhz`, `flo`, `fhi`], [MHz],
    $epsilon$, [Test toleransı (güvenlik payı)], [`err`], [—],
    $C$, [Saat çevrimi cinsinden pencere sınırı], [`c[...]`], [clk],
    table.cell(colspan: 4)[_Verici (HI-8597)_],
    $P_"FPGA"$, [FPGA'nın ürettiği darbe süresi], [`fpga_pulse`], [µs],
    $Delta_"thr", Delta_"drv"$, [FPGA→driver eşik kayması, driver gecikme asimetrisi], [`d_thr`, `d_drv`], [µs],
    $P_"line"$, [Hattaki darbe, %10 → %10 noktaları arası (HI-8597 tanımı)], [`line_pulse`], [µs],
    $X_"line"$, [Hattaki ½ bit time, ARINC 429 Standart tanımı], [`line_x`], [µs],
    botrule,
  ),
  caption: [Raporda kullanılan semboller. MIN / NOM / MAX üçlüleri kodda `(min, nom, max)` biçiminde tutulur.],
  kind: table,
) <tab:semboller>

// ================================================================== 1 GİRİŞ
= Giriş

== Problem tanımı

ARINC 429 alıcısı olarak çalışan bir FPGA, gelen her bitin darbe (Pulse) ve bit sürelerini saat çevrimi cinsinden sayar ve bu süreler önceden yüklenmiş sınırların dışına çıktığında hata üretir. Sınırların yanlış seçilmesi iki tür hataya yol açar: pencere gereğinden *dar* seçilirse standarda tamamen uygun bir verici reddedilir (yanlış alarm); gereğinden *geniş* seçilirse bozuk bir sinyal kabul edilir (kaçırılan hata). Doğru pencere, ARINC 429'un izin verdiği bütün dalga formlarının alıcı ve FPGA zincirinden geçtikten sonra oluşturabileceği en kısa ve en uzun süreleri eksiksiz kapsamalı, bunların dışında kalan süreleri ise mümkün olduğunca dışarıda bırakmalıdır.

== Yöntem

Analiz, sinyal zincirindeki her elemanın süreye katkısını ayrı ayrı modelleyen bir *zaman bütçesi* yaklaşımıyla yapılır. Her katkı için standarttan veya datasheet'ten alınan MIN / NOM / MAX değerleri kullanılır; sonuç penceresi, bütün katkıların darbeyi kısaltan yöndeki birleşimi ($P_"min"$) ile uzatan yöndeki birleşimi ($P_"max"$) arasında kurulur. Elde edilen süreler test toleransı ve saat toleransıyla genişletilerek saat çevrimine yuvarlanır.

== Raporun düzeni

@sec:arinc'de ARINC 429 fiziksel katmanının zaman tanımları ve ölçüm noktaları kaynaktan doğrulanır. @sec:model sinyal zincirini, RX decoder'ının süre denetim mantığını ve model varsayımlarını tanımlar. @sec:rx alıcı pencerelerini sekiz aşamada türetir; @sec:tx verici tarafını inceler. @sec:sonuc sonuçları ve TX–RX uyumunu özetler; @sec:dogrulama doğrulama yöntemini, @sec:sinirlar modelin sınırlarını verir. Ekler; varsayımların kaynak durumunu, tam sayısal tabloları ve revizyon geçmişini içerir.

Aksi belirtilmedikçe sayısal örnekler şu referans çalışma noktası içindir: *High Speed (100 kbps), $f = 50$ MHz, ±50 ppm, $epsilon = 0.05$, alıcı HI-8591, FPGA girişi LVCMOS33, line driver HI-8597.*

// ================================================================== 2 ARINC
= ARINC 429 fiziksel katman tanımları <sec:arinc>

== Bit hızı, seviyeler ve kodlama

ARINC 429 iki bit hızı tanımlar ve aynı hat üzerinde ikisinin birlikte kullanılmasına izin vermez @aim-tutorial. Veri, HIGH / NULL / LOW üç seviyeli bipolar Return-to-Zero (RZ) biçiminde kodlanır @arinc429: "1" biti ilk yarı periyotta HIGH, "0" biti LOW seviyesindedir ve her bit ikinci yarı periyotta NULL'a döner (@fig:rz). Her bitin NULL ile bitmesi sinyali kendinden saatli kılar. Word'ler arasında en az dört bit süresi NULL bulunur @aim-api. Temel parametreler @tab:arinc-temel'de verilmiştir. Standardın aslı @arinc429 ücretli ve telif korumalı olduğundan bu çalışmada değerler, standardı özetleyen @aim-tutorial ve @aim-api'den alınmıştır; lisanslı bir kopya varsa tablo ve şekiller oradan da teyit edilebilir.

#figure(
  table(
    columns: (auto, 1fr, 1fr),
    align: (left, left, left),
    toprule,
    table.header([*Parametre*], [*Değer*], [*Kaynak*]),
    midrule,
    [Low Speed (LS)], [12.5 kbps; izinli aralık 12–14.5 kbps], [@aim-api, @aim-tutorial s. 11],
    [High Speed (HS)], [100 kbps ± 1 %], [@aim-api, @aim-tutorial s. 11],
    [Verici çıkışı], [HIGH +10 V ± 1 V · NULL 0 V ± 0.5 V · LOW −10 V ± 1 V], [@aim-tutorial s. 11],
    [Alıcı girişi], [HIGH +6.5…13 V · NULL +2.5…−2.5 V · LOW −6.5…−13 V], [@aim-tutorial s. 11],
    [Word gap], [En az 4 bit süresi NULL], [@aim-api s. 3],
    [Bit sırası], [Label MSB önce; kalan 24 bit LSB önce], [@aim-api s. 4],
    [Hat], [78 Ω blendajlı bükümlü çift; verici çıkış empedansı 75 Ω ± 5 Ω; alıcı girişi ≥ 8 kΩ; en çok 20 alıcı], [@aim-tutorial s. 10],
    botrule,
  ),
  caption: [ARINC 429 fiziksel katmanının temel parametreleri.],
) <tab:arinc-temel>

#figure(
  image("fig/f02_bipolar_rz.svg", width: 100%),
  caption: [Bipolar RZ kodlama: "10110" bit dizisi ve ardından gelen word gap (HS, nominal, HI-8597 eğimi 1.5 µs). $X$ ve $Y$ her bitin yükselen rampa başından ölçülür.],
) <fig:rz>

== Dalga formu zaman parametreleri

Dalga formunun zaman parametreleri ve toleransları @aim-tutorial'in "Waveform Parameters" bölümünde (s. 12) tanımlanmıştır ve @tab:dalga'da özetlenmiştir. Uygulamanın `SpecProfile` varsayılanları bu tabloyla aynıdır; HI-8597'nin eğim aralıkları (HS 1.0/1.5/2.0 µs, LS 5/10/15 µs) da bu sınırlarla örtüşür @hi8597.

#figure(
  table(
    columns: (auto, auto, 1fr, 1fr),
    align: (left, center, left, left),
    toprule,
    table.header([*Parametre*], [*Sembol*], [*High Speed*], [*Low Speed*]),
    midrule,
    [Bit hızı], $R$, [100 kbps ± 1 %], [12–14.5 kbps ± 1 %],
    [1 bit time], $Y$, [10 µs ± 2.5 %], [$1\/R$ ± 2.5 %],
    [½ bit time], $X$, [5 µs ± 5 %], [$Y\/2$ ± 5 %],
    [Rise Time], $t_r$, [1.5 µs ± 0.5 µs], [10 µs ± 5 µs],
    [Fall Time], $t_f$, [1.5 µs ± 0.5 µs], [10 µs ± 5 µs],
    botrule,
  ),
  caption: [ARINC 429 dalga formu zaman parametreleri @aim-tutorial.],
) <tab:dalga>

== Ölçüm noktaları <sec:olcum>

Hesabın en hassas girdisi, $X$ ve $Y$ sürelerinin dalga formunun hangi noktasından ölçüldüğüdür. @aim-tutorial s. 12'deki şekil vektörel çizimdir; çizgilerin koordinatları PDF'ten doğrudan okunarak ölçüm noktaları belirlenmiştir (@tab:koordinat). Rise ve Fall Time okları rampanın %10 ve %90 kesişimlerine, ½ bit time ve 1 bit time okları ise rampaların *başladığı köşelere* oturmaktadır.

#figure(
  table(
    columns: (auto, auto, 1fr),
    align: (left, center, left),
    toprule,
    table.header([*Şekildeki öğe*], [*$x$ aralığı (pt)*], [*Dalga formundaki karşılığı*]),
    midrule,
    [Rampa köşeleri], [162–207, 270–315], [Yükselen ve düşen rampanın %0 ve %100 köşeleri],
    [Rise Time oku], [167–204], [Yükselen kenarın %10 ve %90 noktaları (166.5; 202.5)],
    [Fall Time oku], [274–310], [Düşen kenarın %90 ve %10 noktaları (274.5; 310.5)],
    [½ bit time oku], [162–270], [Yükselen rampanın başı → düşen rampanın başı],
    [1 bit time oku], [162–378], [Yükselen rampanın başı → sonraki bitin geçiş başı],
    botrule,
  ),
  caption: [@aim-tutorial s. 12 şeklinden okunan vektör koordinatları.],
) <tab:koordinat>

Buradan raporun ve uygulamanın *ARINC 429 Standart* olarak adlandırdığı ölçüm tanımı elde edilir (@fig:olcum). Yükselen rampanın başlangıç anı $t_(R 0)$, düşen rampanın başlangıç anı $t_(F 0)$ ve bir sonraki bitin rampa başı $t'_(R 0)$ ile gösterilirse:

$ X = t_(F 0) - t_(R 0), quad quad Y = t'_(R 0) - t_(R 0) $ <eq:xy>

$ t_r = t(0.9 A) - t(0.1 A) quad "(yükselen)", quad quad t_f = t(0.1 A) - t(0.9 A) quad "(düşen)" $ <eq:trtf>

%10–%90 tanımı *yalnız* Rise ve Fall Time için geçerlidir; $X$ ve $Y$ rampaların başlangıç köşelerinden ölçülür.

#figure(
  image("fig/f01_olcum_tanimlari.svg", width: 100%),
  caption: [ARINC 429 Standart ölçüm tanımları (@aim-tutorial s. 12 şeklinin ölçekli karşılığı, HS nominal). Kareler $X$ ve $Y$'nin referans noktalarını, daireler $t_r$ ve $t_f$'nin %10 / %90 noktalarını gösterir.],
) <fig:olcum>

// ================================================================== 3 MODEL
= Sistem modeli <sec:model>

== Sinyal zinciri

FPGA'nın ölçtüğü darbe, hattaki $X$ süresinin birebir kopyası değildir. Hat ile decoder arasında dört fiziksel etki bulunur (@fig:zincir):

+ *Eşik etkisi.* Hat gerilimi anında değil, $T_r$ süren bir rampayla yükselir. Alıcı, rampanın başında değil, girişin $V_1 approx 6$ V eşiğini geçtiği anda "ONE/ZERO" kararı verir; darbenin başı gecikir. Darbenin sonunda giriş $V_N approx 3.3$ V eşiğinin altına düşen rampanın ortasında indiğinden darbe uzar.
+ *Alıcı gecikmesi.* HI-8591 bir kenarı 0–1000 ns geciktirir @hi8591. Yükselen ve düşen kenar gecikmeleri birbirinden bağımsızdır.
+ *FPGA giriş eşiği.* Alıcı çıkışının 0 → VCC geçişi sonlu sürer; FPGA kenarı $V_"IL"$ ile $V_"IH"$ arasındaki bir noktada algılar.
+ *Saat kuantalaması.* FPGA süreyi tam saat çevrimi olarak ölçer; sistem saati de ±ppm toleranslıdır.

#figure(
  image("fig/f03_sinyal_zinciri.svg", width: 100%),
  caption: [ARINC 429 hattından RX decoder'ına sinyal zinciri ve her aşamanın süreye katkısı.],
) <fig:zincir>

== RX decoder'ının süre denetimi <sec:decoder>

Pencerelerin nasıl kullanıldığı, nasıl hesaplanacaklarını belirler. RX decoder'ı (`a429_rx_decoder.vhd`) her bit için tek bir sayaç (`bit_cnt`) tutar. Sayaç pulse'ın ilk saat çevriminde başlar ve null fazında *sıfırlanmadan* saymaya devam eder; böylece bir sonraki pulse geldiğinde sayaç doğrudan bit süresini gösterir. Decoder'a yüklenen süre sınırları yalnızca dört tanedir: `min_pulse`, `max_pulse`, `min_bit` ve `max_bit` (@tab:decoder). Null fazı için ayrı bir süre register'ı *yoktur*; `max_null_err` yalnız null fazındaki glitch toplamını sınırlar.

#figure(
  table(
    columns: (auto, auto, 1fr),
    align: (left, left, left),
    toprule,
    table.header([*Faz*], [*Koşul*], [*Sonuç*]),
    midrule,
    [Pulse sürerken], [`bit_cnt` ≥ `max_pulse`], [Pulse Stuck hatası],
    [Pulse → Null], [`bit_cnt` < `min_pulse`], [Pulse Glitch hatası],
    [Null → sonraki Pulse], [`bit_cnt` < `min_bit`], [Bit Early hatası],
    [Null sürerken], [`bit_cnt` ≥ `max_bit`], [Bit Timeout hatası],
    [Null (bit 31 sonrası)], [≥ 4 · `min_bit` NULL], [Word tamam; gap ölçümü],
    botrule,
  ),
  caption: [RX decoder'ının süre denetimleri (`ST_PULSE` ve `ST_NULL` durumları).],
) <tab:decoder>

Ölçülen pulse süresi $p$ ve null süresi $n$ (saat çevrimi) ile gösterilirse, bir bitin kabul koşulu sayaç tanımındaki ±1 çevrimlik ayrıntı dışında şudur:

$ C_"minP" <= p <= C_"maxP", quad quad C_"minB" <= p + n <= C_"maxB" $ <eq:kabul>

Buradan null için *ölçülen pulse'a bağlı* bir sınır kendiliğinden çıkar:

$ C_"minB" - p <= n <= C_"maxB" - p $ <eq:nullsinir>

Pulse uzadıkça null için kalan pay aynı ölçüde daralır; bitin toplam süresi ise her durumda ARINC 429'un ±2.5 %'lik $Y$ toleransından türetilen pencereyle denetlenir. Bu, ARINC 429'un bit tanımıyla (@eq:xy) birebir örtüşür: standart $X$ ve $Y$'yi sınırlar, null süresini ayrıca sınırlamaz.

@fig:pn bu kabul bölgesini $(P, N)$ düzleminde gösterir. Mavi paralelkenar decoder'ın kabul bölgesi, koyu bant ARINC 429 ve alıcı zincirinin fiziksel olarak üretebileceği $(P, N)$ çiftleridir. Kesikli dikdörtgen, null için sabit bir $[N_"min", N_"max"]$ penceresi kullanılsaydı oluşacak bölgedir: bu pencere fiziksel bandı kapsar, ancak köşelerinde $P + N > B_"max"$ veya $P + N < B_"min"$ olan, yani bit süresi standart dışı olan çiftleri de kabul eder. Bit tabanlı denetim bu köşeleri dışarıda bırakır.

#figure(
  image("fig/f08_pulse_null_bolgesi.svg", width: 100%),
  caption: [Pulse–Null kabul bölgesi (50 MHz). Decoder bölgesi @eq:kabul'den, fiziksel zarf @eq:pulse ve @eq:null'dan elde edilmiştir. Sabit Null penceresi yalnız karşılaştırma amacıyla çizilmiştir; donanımda bulunmaz.],
) <fig:pn>

#note[
  *Sonuç.* Uygulamanın hesapladığı _Min Null_ ve _Max Null_ değerleri register'a yazılmaz. Bu değerler yalnız iki amaçla kullanılır: (i) null glitch hata sınırının referansı, `max_null_err` $= floor(0.10 dot C_"minN")$ (@sec:turetilen); (ii) glitch filtresinin gerçek bir null'u silmediğinin kontrolü, $C_"GF" < C_"minN"$ (@sec:kontroller).
]

Bit 31'in sonu hattan ayırt edilemez, çünkü bu bitin null'u doğrudan word gap'e karışır. Decoder bu bitin bitişini, bit 31'in pulse süresi ile bit 30'un null süresinin toplamı olarak tahmin eder ve tahmini $[C_"minB", C_"maxB"]$ aralığına sınırlar; gap ölçümü bu tahmini bitişten başlar.

== Model varsayımları <sec:varsayim>

/ V1 — Doğrusal rampa: Hat kenarları doğrusal kabul edilir. Gerçek kenar RC karakterli olabilir; %10–%90 tanımı bu farkı sınırlar.
/ V2 — Rampa oranı: Doğrusal bir rampada %10–%90 aralığı tam rampanın $k = 0.8$'idir. Bu nedenle tam rampa süreleri $T_r = t_r \/ k$ ve $T_f = t_f \/ k$'dır; HS nominal için $T_r = 1.5 \/ 0.8 = 1.875$ µs.
/ V3 — Kablo: Hat uzunluğu, stub ve alıcı sayısı ayrıca modellenmez; etkileri $A_"MIN"…A_"MAX"$ = 6.5…13 V genlik aralığı ve eğim toleransıyla kapsanır.
/ V4 — En kötü durum: Her süre için üç senaryo hesaplanır: bütün etkilerin darbeyi kısalttığı $P_"min"$, tipik değerlerin kullanıldığı NOM ve bütün etkilerin darbeyi uzattığı $P_"max"$.

// ================================================================== 4 RX
= Alıcı (RX) zamanlama analizi <sec:rx>

== Bit ve ½ bit pencereleri

Standardın izin verdiği en kısa ve en uzun $Y$ ve $X$ süreleri, bit hızı aralığının uçlarından ve bağıl toleranslardan elde edilir ($R$ kbps cinsinden olduğundan $1000\/R$ süreyi µs olarak verir):

$ T_("bit,MIN") = 1000 / R_"MAX" (1 - delta_"bit"), quad T_("bit,NOM") = 1000 / R_"NOM", quad T_("bit,MAX") = 1000 / R_"MIN" (1 + delta_"bit") $ <eq:tbit>

$ T_(1\/2,"MIN") = 1000 / (2 R_"MAX") (1 - delta_(1\/2)), quad T_(1\/2,"NOM") = T_("bit,NOM") / 2, quad T_(1\/2,"MAX") = 1000 / (2 R_"MIN") (1 + delta_(1\/2)) $ <eq:thalf>

En yüksek hız MIN sınırına, en düşük hız MAX sınırına yazılır; çünkü LS profilinde (12–14.5 kbps) alıcı aralıktaki her hızı kabul etmek zorundadır. ±1 %'lik hız toleransı ayrıca eklenmez: HS'te 100 kbps ± 1 % bit süresini 9.90–10.10 µs yapar ve bu aralık ±2.5 %'lik $Y$ penceresinin (9.75–10.25 µs) içindedir. LS'te 12–14.5 kbps ± 1 % 68.28–84.18 µs'ye karşılık gelir ve uygulamanın 12–14.5k penceresi (67.24–85.42 µs) tarafından kapsanır.

#figure(
  table(
    columns: (auto, 1fr, 1fr, 1fr),
    align: (left, right, right, right),
    toprule,
    table.header([*Profil*], [*MIN*], [*NOM*], [*MAX*]),
    midrule,
    [HS, $T_"bit"$], [$1000\/100 dot 0.975 = 9.75$], [10], [$1000\/100 dot 1.025 = 10.25$],
    [HS, $T_(1\/2)$], [$5 dot 0.95 = 4.75$], [5], [$5 dot 1.05 = 5.25$],
    [LS 12.5k, $T_"bit"$ / $T_(1\/2)$], [78 / 38], [80 / 40], [82 / 42],
    [LS 12–14.5k, $T_"bit"$], [$1000\/14.5 dot 0.975 = 67.241$], [80], [$1000\/12 dot 1.025 = 85.417$],
    botrule,
  ),
  caption: [Bit ve ½ bit pencereleri (µs).],
) <tab:tbit>

== $X$ referansının seçimi

Eşik etkisinin hesabı, $X$'in rampa üzerinde nerede başlayıp bittiğine bağlıdır. Bu bilgi iki katsayıyla ifade edilir: $c_r$, $X$'in başladığı noktanın yükselen rampa üzerindeki konumu (tam rampanın oranı olarak); $c_f$, $X$'in bittiği noktanın düşen geçişteki seviyesi ($A$'ya oranı). Uygulama iki seçenek sunar (@tab:cref). Varsayılan *ARINC 429 Standart* seçeneği @sec:olcum'deki tanımın doğrudan karşılığıdır; eski sürümlerde farklı adlarla kaydedilmiş proje dosyaları açıldığında bu seçeneğe çevrilir.

#figure(
  table(
    columns: (auto, 1fr, 1fr, auto, auto),
    align: (left, left, left, center, center),
    toprule,
    table.header([*Seçenek*], [*$X$'in başlangıcı*], [*$X$'in bitişi*], [$c_r$], [$c_f$]),
    midrule,
    [*ARINC 429 Standart* (varsayılan)], [Yükselen rampanın başı (%0)], [Düşen rampanın başı (%100 seviyesi)], [0], [1],
    [%50 – %50], [Yükselen kenarın %50 noktası], [Düşen kenarın %50 noktası], [0.5], [0.5],
    botrule,
  ),
  caption: [½ bit time ölçüm referansı seçenekleri.],
) <tab:cref>

== Eşik etkisi <sec:esik>

Zaman başlangıcı yükselen rampanın başı ($t_(R 0) = 0$) alınsın. Giriş $T_r$ sürede 0'dan $A$'ya doğrusal olarak yükselir; alıcının One/Zero kararını verdiği an girişin $V_1$'i geçtiği andır:

$ t_"on" = V_1 / A dot T_r = V_1 / A dot t_r / k $ <eq:ton>

*Yükselen kenar.* $X$, $c_r T_r$ anında başlar; alıcı darbeyi bu noktadan $(V_1\/A - c_r) T_r$ sonra başlatır ve darbe bu kadar *kısalır*. *Düşen kenar.* $X$, düşen geçişin $c_f$ seviyesinde biter; düşen rampa bu noktadan $(1 - c_f) T_f$ önce başlar. Giriş $V_N$'nin altına rampa başından $(1 - V_N\/A) T_f$ sonra iner; bu an $X$'in bitişinden $(c_f - V_N\/A) T_f$ sonradır ve darbe bu kadar *uzar*. Buna göre:

$ x = V_1 / A - c_r, quad E_r = -x dot t_r / k ; quad quad y = c_f - V_N / A, quad E_f = y dot t_f / k $ <eq:esik>

ARINC 429 Standart tanımında ($c_r = 0$, $c_f = 1$) @eq:esik şu biçime indirgenir:

$ E_r = - V_1 / A dot t_r / k, quad quad E_f = (1 - V_N / A) dot t_f / k $ <eq:esik-std>

Yani $|E_r|$ yükselen rampa başından $V_1$ eşiğine kadar, $E_f$ ise düşen rampa başından $V_N$ eşiğine kadar geçen süredir (@fig:esik-hs).

*En kötü köşeler.* $P_"min"$ için $x$ en büyük, $y$ en küçük seçilir; $P_"max"$ için tersi. Eğim için her iki uç denenir ve darbeyi en çok kısaltan / uzatan sonuç alınır; böylece $x$ veya $y$'nin işareti ne olursa olsun (örneğin %50 referansında $x$ negatif olabilir) doğru uç seçilmiş olur (@tab:kose).

#figure(
  table(
    columns: (auto, 1fr, 1fr, auto),
    align: (left, left, left, left),
    toprule,
    table.header([*Senaryo*], [$x$], [$y$], [*Eğim seçimi*]),
    midrule,
    [$P_"min"$], [$x_1 = V_(1,"MAX") \/ A_"MIN" - c_r$], [$y_1 = c_f - V_(N,"MAX") \/ A_"MIN"$], [$min$ (iki uç)],
    [NOM], [$x_N = V_(1,"NOM") \/ 10 "V" - c_r$], [$y_N = c_f - V_(N,"NOM") \/ 10 "V"$], [$t_"NOM"$],
    [$P_"max"$], [$x_2 = V_(1,"MIN") \/ A_"MAX" - c_r$], [$y_2 = c_f - V_(N,"MIN") \/ A_"MAX"$], [$max$ (iki uç)],
    botrule,
  ),
  caption: [Eşik etkisinde en kötü köşelerin seçimi. NOM'da $A = 10$ V kullanılır @hi8591.],
) <tab:kose>

HI-8591'in eşik değerleri @tab:hi8591'de verilmiştir. HS için sayısal çözüm @tab:esik-hs'dedir.

#figure(
  table(
    columns: (auto, auto, auto, auto, 1fr),
    align: (left, center, center, center, left),
    toprule,
    table.header([*Parametre*], [*MIN*], [*NOM*], [*MAX*], [*Kaynak / durum*]),
    midrule,
    [$V_1$ (V)], [5.5], [6.0], [*6.5*], [NOM ve MAX @hi8591 s. 1–2 (MAX garanti); MIN varsayım],
    [$V_N$ (V)], [*2.5*], [3.3], [4.0], [NOM ve MIN @hi8591 s. 1–2 (MIN garanti); MAX varsayım],
    [$t_"PLH"$, $t_"PHL"$ (ns)], [0], [600], [*1000*], [@hi8591 s. 4 (VCC 3.3 V ± 10 %); MIN fiziksel alt sınır],
    [$t_"rr"$, $t_"fr"$ (ns)], [0], [15], [*50*], [@hi8591 s. 4, %10–%90, $C_L = 50$ pF],
    [VCC (V)], [2.97], [3.3], [3.63], [@hi8591, "3.3 V ± 10 %"],
    [VOH#sub[MIN] / VOL#sub[MAX] (V)], [2.4 / 0.4], [], [], [@hi8591 VOH2 / VOL2],
    botrule,
  ),
  caption: [HI-8591 alıcı parametreleri. Kalın değerler datasheet garantisidir. Varsayılan köşelerde $V_1 - V_N$ farkı 2.5 V ve 3.0 V olup datasheet'teki "en az 2 V" histerezisiyle çelişmez.],
) <tab:hi8591>

#figure(
  table(
    columns: (auto, 1fr, 1fr, 1fr),
    align: (left, left, left, left),
    toprule,
    table.header([], [*$P_"min"$*], [*NOM*], [*$P_"max"$*]),
    midrule,
    [$x$], [$6.5\/6.5 = 1.00000$], [$6.0\/10 = 0.6$], [$5.5\/13 = 0.42308$],
    [$E_r$ (µs)], [$min(-1 dot 1.0, -1 dot 2.0)\/0.8 = bold(-2.50000)$], [$-0.6 dot 1.5\/0.8 = bold(-1.12500)$], [$max(-0.42308 dot 1.0, -0.42308 dot 2.0)\/0.8 = bold(-0.52885)$],
    [$y$], [$1 - 4.0\/6.5 = 0.38462$], [$1 - 3.3\/10 = 0.67$], [$1 - 2.5\/13 = 0.80769$],
    [$E_f$ (µs)], [$min(0.38462 dot 1.0, 0.38462 dot 2.0)\/0.8 = bold(0.48077)$], [$0.67 dot 1.5\/0.8 = bold(1.25625)$], [$max(0.80769 dot 1.0, 0.80769 dot 2.0)\/0.8 = bold(2.01923)$],
    botrule,
  ),
  caption: [HS eşik etkisi, ARINC 429 Standart ($c_r = 0$, $c_f = 1$).],
) <tab:esik-hs>

$P_"min"$ köşesinde $V_(1,"MAX") = A_"MIN" = 6.5$ V'tur ($x = 1$): alıcı darbeyi ancak rampanın tepesinde tanır. Hem ARINC 429 hem HI-8591 bu noktayı garanti ettiğinden $P_"min"$ bu sınırın ötesine geçemez. LS 12.5 kbps için aynı $x$ ve $y$ değerleriyle (eğimler 5/10/15 µs) $E_r = -18.750 \/ -7.500 \/ -2.644$ µs ve $E_f = 2.404 \/ 8.375 \/ 15.144$ µs bulunur (@fig:esik-ls).

#figure(
  image("fig/f04_rx_esik_hs.svg", width: 100%),
  caption: [HS: giriş rampası, alıcı eşikleri ve FPGA'da görülen darbe. Kareler $X$'in ölçüm noktalarını, siyah daireler eşik kesişimlerini gösterir. Alt izler, $D_r$ ve $D_f$ gecikmeleri eklenmiş FPGA girişidir.],
) <fig:esik-hs>

#figure(
  image("fig/f05_rx_esik_ls.svg", width: 100%),
  caption: [LS 12.5 kbps için @fig:esik-hs'nin karşılığı.],
) <fig:esik-ls>

== FPGA giriş eşiğinin konumu

Alıcı çıkışı 0'dan VCC'ye salınır; FPGA kenarı $V_"IL,MAX"$ ile $V_"IH,MIN"$ arasındaki bir noktada algılar. Eşiğin salınıma oranı üç köşe için:

$ v_"low" = V_"IL" / V_"CC,MAX", quad quad v_"NOM" = (V_"IL" + V_"IH") / (2 V_"CC,NOM"), quad quad v_"high" = V_"IH" / V_"CC,MIN" $ <eq:v>

LVCMOS33 @jesd8c için $v_"low" = 0.8\/3.63 = 0.22039$, $v_"NOM" = 1.4\/3.3 = 0.42424$ ve $v_"high" = 2.0\/2.97 = 0.67340$'tır. $P_"min"$'de her iki kenarda *aynı* fiziksel eşik ($v_"high"$) kullanılır: yükselen kenar geç, düşen kenar erken algılanır. $P_"max"$'ta $v_"low"$ kullanılır.

== Kenar gecikmesi

@hi8591 Figure 3, $t_"PLH"$ ve $t_"PHL"$'yi diferansiyel giriş kenarından çıkış kenarına kadar tanımlar, ancak yüzde seviyesi belirtmez. Model bu gecikmeyi *komparatörün eşik geçiş anından* çıkışın %50 noktasına kadar yorumlar. Gerekçesi şudur: datasheet test koşulunda giriş eğimi verilmemiştir ve giriş eğiminden bağımsız tek anlamlı başlangıç noktası komparatörün tetiklendiği andır; girişin eğime bağlı kısmı zaten @sec:esik'te hesaplanmıştır.

Çıkış, $t$ ($t_"rr"$ veya $t_"fr"$, %10–%90) sürede doğrusal geçer ve tam rampası $t\/0.8$'dir. FPGA eşiği $v$, %50 noktasından $(v - 0.5) t\/0.8$ sonra (yükselen kenar) veya önce (düşen kenar) yer alır. Çıkış rampası eşik anından önce başlayamayacağından (nedensellik) %50 noktası en erken $0.5 t\/0.8$ anındadır:

$ G_r (t_P, t, v) = max(t_P, (0.5 t) / 0.8) + ((v - 0.5) t) / 0.8, quad quad G_f (t_P, t, v) = max(t_P, (0.5 t) / 0.8) + ((0.5 - v) t) / 0.8 $ <eq:g>

$G$, $t$'ye göre parçalı doğrusal ve dış bükeydir (@fig:gecikme). Bu nedenle maksimumu aralığın uçlarında, minimumu ise uçlarda veya kırılma noktasında ($0.5 t\/0.8 = t_P$, yani $t = 1.6 t_P$) bulunur; kod bu noktaları açıkça dener (`edge_delays`). $P_"min"$ için $D_r$ büyük ve $D_f$ küçük, $P_"max"$ için tersi seçilir (@tab:gecikme). Gecikmeler bit hızına bağlı değildir.

#figure(
  image("fig/f06_kenar_gecikmesi.svg", width: 72%),
  caption: [Eşik anından FPGA algılamasına kenar gecikmesi $G(t_P, t, v)$, @eq:g. Gölgeli bölge HI-8591'in çıkış geçiş süresi aralığıdır.],
) <fig:gecikme>

#figure(
  table(
    columns: (auto, 1fr, 1fr, 1fr),
    align: (left, left, left, left),
    toprule,
    table.header([], [*$P_"min"$*], [*NOM*], [*$P_"max"$*]),
    midrule,
    [$D_r$], [$max_t G_r (1000, t, 0.6734)$; $t = 50$ ns: $1000 + 0.1734 dot 62.5 = bold(1.01084)$ µs], [$G_r (600, 15, 0.42424) = bold(0.59858)$ µs], [$min_t G_r (0, t, 0.2204)$; $t = 0$: $bold(0)$],
    [$D_f$], [$min_t G_f (0, t, 0.6734)$; $t = 0$: $bold(0)$], [$G_f (600, 15, 0.42424) = bold(0.60142)$ µs], [$max_t G_f (1000, t, 0.2204)$; $t = 50$ ns: $bold(1.01748)$ µs],
    botrule,
  ),
  caption: [Kenar gecikmesi köşe değerleri (HS ve LS için aynı).],
) <tab:gecikme>

== Pulse ve Bit bütçesi

Önceki aşamaların katkıları toplanarak FPGA'nın ölçeceği darbe süresi elde edilir:

$ P = T_(1\/2) + E_r + E_f + D_f - D_r $ <eq:pulse>

Bit süresi gecikmelerden etkilenmez, çünkü ardışık iki yükselen kenar aynı gecikmeyle kayar:

$ B = T_"bit" $ <eq:bit>

Null süresi decoder'da ayrıca sınırlanmaz (@sec:decoder); türetilmiş sınırları, bit ve pulse sınırlarının en kötü birleşiminden hesaplanır ve yalnız @sec:turetilen ile @sec:kontroller'de kullanılır:

$ N_"MIN" = max(0, B_"MIN" - P_"MAX"), quad N_"NOM" = B_"NOM" - P_"NOM", quad N_"MAX" = B_"MAX" - P_"MIN" $ <eq:null>

#figure(
  image("fig/f07_pulse_butcesi.svg", width: 100%),
  caption: [Pulse bütçesi, @eq:pulse: (a)–(c) HS, (d)–(f) LS 12.5 kbps. Gri sütun $T_(1\/2)$, mavi sütunlar darbeyi uzatan, turuncu sütunlar kısaltan katkılardır.],
) <fig:butce>

#figure(
  table(
    columns: (auto, 1fr, 1fr, 1fr),
    align: (left, left, left, left),
    toprule,
    table.header([*HS*], [*$P_"min"$*], [*NOM*], [*$P_"max"$*]),
    midrule,
    [$P$], [$4.75 - 2.5 + 0.48077 + 0 - 1.01084 = bold(1.71993)$], [$5 - 1.125 + 1.25625 + 0.60142 - 0.59858 = bold(5.13409)$], [$5.25 - 0.52885 + 2.01923 + 1.01748 - 0 = bold(7.75786)$],
    [$B$], [*9.75*], [*10*], [*10.25*],
    [$N$ (türetilmiş)], [$9.75 - 7.75786 = 1.99214$], [$10 - 5.13409 = 4.86591$], [$10.25 - 1.71993 = 8.53007$],
    midrule,
    [LS 12.5k, $P$], [$38 - 18.75 + 2.40385 - 1.01084 = bold(20.64301)$], [*40.87784*], [$42 - 2.64423 + 15.14423 + 1.01748 = bold(55.51748)$],
    [LS 12.5k, $N$], [22.48252], [39.12216], [61.35699],
    botrule,
  ),
  caption: [FPGA'da görülen süreler (µs).],
) <tab:pulse>

== Test toleransı ve saat kuantalaması

µs cinsinden sınırlar, sınırdaki geçerli bir darbe hiçbir koşulda reddedilmeyecek biçimde saat çevrimine çevrilir. Önce sınır $epsilon$ kadar genişletilir, ardından saat toleransının en kötü yönü uygulanır:

$ f_"lo" = f (1 - "ppm" / 10^6), quad quad f_"hi" = f (1 + "ppm" / 10^6) $ <eq:fclk>

$ C_"MIN" = floor(S_"MIN" (1 - epsilon) dot f_"lo"), quad quad C_"MAX" = ceil(S_"MAX" (1 + epsilon) dot f_"hi") $ <eq:clk>

Burada $S$, pencere sınırı olan süredir ($P$, $B$ veya $N$). MIN sınırında $f_"lo"$ ve aşağı yuvarlama kullanılır, çünkü saat yavaşsa aynı süre daha az çevrimle sayılır ve aşağı yuvarlama pencereyi genişletir; MAX sınırında simetrik olarak $f_"hi"$ ve yukarı yuvarlama kullanılır. 50 MHz ve ±50 ppm için $f_"lo" = 49.9975$ MHz, $f_"hi" = 50.0025$ MHz'dir.

#figure(
  table(
    columns: (auto, 1fr, 1fr, auto),
    align: (left, left, left, right),
    toprule,
    table.header([*HS*], [*µs ($epsilon$ dahil)*], [*$times f$*], [*clk*]),
    midrule,
    [Min Pulse], [$1.71993 dot 0.95 = 1.63394$], [$times 49.9975 = 81.69$], [*81*],
    [Max Pulse], [$7.75786 dot 1.05 = 8.14575$], [$times 50.0025 = 407.31$], [*408*],
    [Min Bit], [$9.75 dot 0.95 = 9.2625$], [$times 49.9975 = 463.10$], [*463*],
    [Max Bit], [$10.25 dot 1.05 = 10.7625$], [$times 50.0025 = 538.15$], [*539*],
    midrule,
    [Min Null (türetilmiş)], [$1.99214 dot 0.95 = 1.89253$], [$times 49.9975 = 94.62$], [94],
    [Max Null (türetilmiş)], [$8.53007 dot 1.05 = 8.95657$], [$times 50.0025 = 447.85$], [448],
    botrule,
  ),
  caption: [HS saat çevrimi sınırları. Üst dört satır decoder register'larıdır; Null satırları yalnız türetilmiş limitlerde kullanılır.],
) <tab:clk>

LS 12.5 kbps için Min/Max Pulse 980/2915, Min/Max Bit 3704/4306 clk'tir; türetilmiş Min/Max Null 1067/3222 clk'tir.

== Türetilen limitler <sec:turetilen>

Word gap eşiği ve glitch limitleri pencere değerlerinden türetilir (@tab:turetilen). Glitch filtresi oranı (0.25) ve glitch hata oranları (0.10) tasarım tercihidir; bir standarttan gelmez.

#figure(
  table(
    columns: (auto, 1fr, auto, auto),
    align: (left, left, right, right),
    toprule,
    table.header([*Değer*], [*Formül*], [*HS*], [*LS 12.5k*]),
    midrule,
    [Word gap eşiği], [$C_"gap" = 4 C_"minB"$], [1852], [14816],
    [Glitch filtresi], [$max(1, floor(0.25 dot C_"minP"))$], [20], [245],
    [Pulse glitch sınırı], [$floor(0.10 dot C_"minP")$], [8], [98],
    [Null glitch sınırı], [$floor(0.10 dot C_"minN")$], [9], [106],
    [Gap glitch sınırı], [$floor(0.10 dot C_"gap")$], [185], [1481],
    botrule,
  ),
  caption: [Türetilen limitler (clk, 50 MHz).],
) <tab:turetilen>

Word gap eşiğinin $4 C_"minB"$ seçilmesinin gerekçesi şudur: @eq:nullsinir'e göre word içindeki bir null en fazla $C_"maxB" - C_"minP"$ sürebilir (HS'te $539 - 81 = 458$ clk, yaklaşık 0.9 bit). Gerçek bir gap ise en az dört bittir. $4 C_"minB" = 1852$ clk eşiği bu iki durumu güvenle ayırır.

== Tutarlılık koşulları <sec:kontroller>

Hesap motoru her çalıştırmada @tab:kontrol'deki koşulları denetler. Pulse tepesinde düz bölge koşulu, ARINC 429 Standart tanımında "yükselen rampa düşen rampa başlamadan tamamlanmalıdır" koşuluna, yani $T_(1\/2,"MIN") > T_(r,"MAX")$'a indirgenir:

$ T_(1\/2,"MIN") - (1 - c_r) t_(r,"MAX") / k - (1 - c_f) t_(f,"MAX") / k > 0 $ <eq:duz>

#figure(
  table(
    columns: (1fr, auto, auto),
    align: (left, left, left),
    toprule,
    table.header([*Koşul*], [*İfade*], [*HS sonucu*]),
    midrule,
    [Alıcı en zayıf geçerli sinyali tanır], [$V_(1,"MAX") <= A_"MIN"$], [$6.5 <= 6.5$ ✓],
    [Eşikler çakışmaz], [$V_(N,"MAX") < V_(1,"MIN")$], [$4.0 < 5.5$ ✓],
    [Pulse tepesinde düz bölge vardır], [@eq:duz], [$4.75 - 2.5 = 2.25$ µs ✓],
    [Glitch filtresi gerçek darbeyi silmez], [$C_"GF" < C_"minP"$, $C_"GF" < C_"minN"$], [$20 < 81$, $20 < 94$ ✓],
    [Pulse ve bit pencereleri ayrıktır], [Max Pulse < Min Bit], [$8.15 < 9.26$ µs ✓],
    [Alıcı FPGA'yı doğru seviyede sürer], [$"VOH" >= V_"IH"$, $"VOL" <= V_"IL"$], [$2.4 >= 2.0$, $0.4 <= 0.8$ ✓],
    botrule,
  ),
  caption: [RX tutarlılık koşulları. Varsayılan HS ve LS profillerinin tamamında koşullar sağlanır.],
) <tab:kontrol>

// ================================================================== 5 TX
= Verici (TX) zamanlama analizi <sec:tx>

== Saat çevrimi değerleri

Verici, bit ve pulse sürelerini nominal değerlerden yuvarlayarak üretir:

$ C_"bit" = max(2, "round"(T_("bit,NOM") f)), quad C_"pulse" = "round"(T_(1\/2,"NOM") f), quad C_"null" = C_"bit" - C_"pulse", quad C_"gap" = 4 C_"bit" $ <eq:txclk>

HS için Bit/Pulse/Null = 500/250/250 clk ve gap 2000 clk; LS 12.5 kbps için 4000/2000/2000 clk ve gap 16000 clk'tir. "Gecikme telafisi" seçeneği etkinse $C_"pulse"$ nominal $Delta_"drv" + Delta_"thr"$ kadar kısaltılır; "gap marjı" etkinse $C_"gap" = ceil(4 T_"bit" f_"hi")$ olur. RTL'de `a429_tx_transmitter`, 32. bitin null süresinin ardından `gap_dur` kadar ek NULL ürettiğinden hattaki toplam NULL $C_"null" + C_"gap"$'tir (HS: 45 µs).

== Hattaki darbe süresi

FPGA çıkışı $f_"lo"…f_"hi"$ aralığındaki bir saatle sayıldığından:

$ P_"FPGA" = (C_"pulse" / f_"hi", C_"pulse" / f, C_"pulse" / f_"lo") $ <eq:pfpga>

Hattaki darbe, FPGA darbesine iki kaymanın eklenmesiyle bulunur:

$ P_"line" = P_"FPGA" + Delta_"thr" + Delta_"drv" $ <eq:pline>

$Delta_"thr"$, FPGA çıkış kenarı ile driver giriş eşiği arasındaki kaymadır. HI-8597, TX1IN girişini $V_"IL" = 0.3 V_"DD"$ ile $V_"IH" = 0.7 V_"DD"$ arasında algılar @hi8597 (3.3 V'ta 0.99 V ve 2.31 V); FPGA çıkış kenarı LVCMOS33 için 3 ns (%10–%90) varsayılır:

$ Delta_"thr" (v) = ((0.5 - v) t_(f,"FPGA") - (v - 0.5) t_(r,"FPGA")) / 0.8 $ <eq:dthr>

$v = 0.7$ için −1.5 ns, $v = 0.3$ için +1.5 ns elde edilir. $Delta_"drv" = t_"phlx" - t_"plhx"$ ise driver'ın gecikme asimetrisidir; datasheet yalnız 500 ns tipik değer verdiğinden asimetri ±150 ns varsayılır.

@hi8597 Figure 2, $t_"plhx"$'i TX1IN kenarından $V_"DIFF"$'in %10 noktasına, $t_"phlx"$'i ise düşen geçişin %10 noktasına (seviyenin %90'ı) kadar tanımlar. Dolayısıyla $P_"line"$, iki geçişin %10 noktaları arasındaki süredir. Bu bir datasheet tanımıdır ve ARINC 429 Standart $X$ tanımıyla özdeş değildir.

== ARINC 429 Standart tanımına dönüşüm

Yükselen rampa, %10 noktasından $0.1 T_r$ önce; düşen rampa, düşen geçişin %10 noktasından (%90 seviyesi) $0.1 T_f$ önce başlar. @eq:xy ile birlikte:

$ t_(R 0) = t_("on",10) - 0.1 T_r, quad quad t_(F 0) = t_("off",10) - 0.1 T_f $ <eq:tr0>

$ X_"line" = t_(F 0) - t_(R 0) = P_"line" + 0.1 (T_r - T_f) $ <eq:xline>

Aynı driver ve aynı SLP ayarında yükselen ve düşen eğim aynı RC devresinden geldiği için $T_r$ ve $T_f$ aynı köşeden alınır: en kısa darbe en yavaş eğimle, en uzun darbe en hızlı eğimle birlikte. Varsayılan HI-8597'de $t_(r,"drv") = t_(f,"drv")$ olduğundan $X_"line" = P_"line"$'dır (@tab:tx, @fig:tx).

#figure(
  table(
    columns: (auto, 1fr, 1fr, 1fr),
    align: (left, right, right, right),
    toprule,
    table.header([*HS*], [*MIN*], [*NOM*], [*MAX*]),
    midrule,
    [$P_"FPGA"$], [$250\/50.0025 = 4.99975$], [5.00000], [5.00025],
    [$Delta_"thr"$], [−0.0015], [0], [+0.0015],
    [$Delta_"drv"$], [−0.150], [0], [+0.150],
    [$P_"line"$ (%10 → %10)], [4.84825], [5.00000], [5.15175],
    [$0.1 (T_r - T_f)$], [0], [0], [0],
    midrule,
    [$X_"line"$ (ARINC 429 Standart)], [*4.84825*], [*5.00000*], [*5.15175*],
    [ARINC $X$ penceresi], [4.75], [5.00], [5.25],
    botrule,
  ),
  caption: [HS hattaki ½ bit time (µs). LS 12.5 kbps için $X_"line"$ = 39.8465 / 40 / 40.1535 µs ve pencere 38–42 µs'dir.],
) <tab:tx>

#figure(
  image("fig/f09_tx_hat.svg", width: 100%),
  caption: [TX zinciri: FPGA TX1IN çıkışı ve HI-8597 hat çıkışı, MIN / NOM / MAX. Daireler HI-8597'nin %10 ölçüm noktalarını gösterir; $X_"line"$ rampa başlarından ölçülür.],
) <fig:tx>

== Eğim ve düz bölgeler

HI-8597'nin SLP girişi profile göre seçilir: $R > 14.5$ kbps ise SLP = 1 (1.5 µs), aksi halde SLP = 0 (10 µs) @hi8597. Darbe tepesindeki ve null fazındaki düz bölge rampa başlarından hesaplanır:

$ "Pulse düz bölgesi" = X_"line" - T_r = P_"line" - 0.9 T_r - 0.1 T_f, quad quad "Null düz bölgesi" = N_"line" - 0.9 T_f - 0.1 T_r $ <eq:txduz>

HS MIN köşesinde Pulse düz bölgesi $4.84825 - (0.9 dot 2.5 + 0.1 dot 2.5) = 2.348$ µs, LS MIN köşesinde 21.10 µs'dir. Pozitif düz bölge, sinyalin tam genliğe ($V_"DIFF" >= 9$ V) ulaşıp yeniden 0 V'a döndüğünü gösterir.

== Verici kontrolleri

Varsayılan HS profilinde bütün TX kontrolleri sağlanır: FPGA VOH (2.4 V) ≥ driver VIH (2.31 V) ve FPGA VOL (0.4 V) ≤ driver VIL (0.99 V); gerçek bit hızı sapması 0.005 % (≤ 1 %); hattaki $Y$ 9.9995–10.0005 µs ve $X_"line"$ 4.848–5.152 µs ile ARINC pencerelerinin içindedir; gap 39.998 µs ≥ 4 · 9.75 µs; driver eğimleri (1.0–2.0 µs, LS 5–15 µs) ve $V_"DIFF"$ (9–11 V) ARINC sınırları içindedir.

// ================================================================== 6 SONUÇ
= Sonuçlar ve TX–RX uyumu <sec:sonuc>

@tab:register, 50 MHz için hesaplanan RX register değerlerini üç profil için özetler. HS ve LS 12.5 kbps değerleri `a429_presets_pkg.vhd` ve `arinc429_ip.vhd` içindeki donanım preset'leriyle aynıdır; tablo doğrudan hesap motorunun çıktısından (`data/sonuclar.json`) üretilmiştir.

#let regrow(name, key) = (name, ..("HS", "LS", "LSW").map(p => [#D.at(p).rx_vars.at(key)]))
#figure(
  table(
    columns: (1fr, auto, auto, auto),
    align: (left, right, right, right),
    toprule,
    table.header([*Register / limit (clk)*], [*HS*], [*LS 12.5k*], [*LS 12–14.5k*]),
    midrule,
    ..regrow([`min_pulse`], "min_pulse"),
    ..regrow([`max_pulse`], "max_pulse"),
    ..regrow([`min_bit`], "min_bit"),
    ..regrow([`max_bit`], "max_bit"),
    ..regrow([`glitch_filter_size`], "glitch_filter_size"),
    ..regrow([`max_pulse_err`], "max_pulse_glitch_error"),
    ..regrow([`max_null_err`], "max_null_glitch_error"),
    ..regrow([`max_gap_err`], "max_gap_glitch_error"),
    midrule,
    ..regrow([Word gap eşiği, $4 C_"minB"$], "word_gap_base"),
    ..regrow([Min Null (türetilmiş)], "min_null"),
    ..regrow([Max Null (türetilmiş)], "max_null"),
    botrule,
  ),
  caption: [RX register değerleri (50 MHz, ±50 ppm, $epsilon = 0.05$, HI-8591, LVCMOS33).],
) <tab:register>

TX'in ürettiği nominal değerler (HS: Pulse 250, Bit 500 clk) RX pencerelerinin içindedir: $81 <= 250 <= 408$ ve $463 <= 500 <= 539$. @eq:nullsinir'e göre 250 clk'lik bir pulse için kabul edilen null aralığı $463 - 250 = 213$ ile $539 - 250 = 289$ clk arasıdır ve TX'in ürettiği 250 clk'lik null bu aralıktadır (@fig:pn'deki üçgen işaret). Bu nedenle loopback testi en kötü köşelerde bile pencere dışına çıkmaz.

// ================================================================== 7 DOĞRULAMA
= Doğrulama <sec:dogrulama>

Raporun sayısal içeriği üç bağımsız yoldan doğrulanmıştır:

+ *Hesap motoru ile tutarlılık.* Şekiller, eklerdeki tablolar ve @tab:register, `tools/elec_doc/gen_figures.py` tarafından uygulamanın `compute` ve `compute_tx` fonksiyonlarından üretilir; elle girilmiş sayı içermez.
+ *Elle yeniden hesaplama.* @tab:esik-hs, @tab:gecikme, @tab:pulse, @tab:clk ve @tab:tx'deki ara adımlar elle hesaplanmış ve hesap motoru çıktısıyla karşılaştırılmıştır.
+ *Donanım ile tutarlılık.* 50 MHz preset'leri `a429/presets.py` ile yeniden hesaplanmış ve VHDL sabitleriyle birebir aynı bulunmuştur. Python test paketi (53 test) başarıyla geçmektedir.

// ================================================================== 8 SINIRLAR
= Modelin sınırları <sec:sinirlar>

*Baskın etki.* HS'te $|E_r| + |E_f|$ 3 µs'yi aşarken alıcı gecikmesi yaklaşık 1 µs'dir. $P_"min"$'in küçük çıkmasının (1.72 µs) nedeni, en zayıf geçerli genliğin (6.5 V), en yüksek eşiğin (6.5 V) ve en yavaş eğimin (2 µs) aynı anda seçilmesidir; bu birleşim fiziksel olarak mümkün olduğundan pencere bu köşeyi kapsamak zorundadır.

*Kablo ve kenar biçimi.* Kablo etkisi ayrıca modellenmez (V3) ve kenarlar doğrusal kabul edilir (V1).

*TX köşe eşleşmesi.* $X_"line"$ hesabında $T_r$ ve $T_f$'nin aynı köşeden geldiği varsayılır. Yükselen ve düşen eğimlerin bağımsız uçlarda olabileceği bir driver için $X_"line"$ aralığı $±0.1 |T_(r,"MAX") - T_(f,"MIN")|$ kadar genişler; HI-8597 HS profilinde bu durumda en kısa $X_"line"$ 4.72 µs olur ve 4.75 µs alt sınırının altına düşer.

*Doğrulanmamış profiller.* HI-8585, HI-8592 ve HS-3182 profilleri bu çalışmada datasheet'lerle doğrulanmamıştır.

// ================================================================== KAYNAKÇA
#bibliography("kaynaklar.yml", title: [Kaynaklar], style: "ieee")

// ================================================================== EKLER
#pagebreak()
#counter(heading).update(0)
#set heading(numbering: "A.1", supplement: [Ek])
#show heading.where(level: 1): it => {
  v(1.1em)
  set text(12.5pt, weight: "bold")
  [Ek #counter(heading).display("A"). #it.body]
  v(0.35em)
}

= Değerlerin kaynak durumu <ek:kaynak>

#figure(
  table(
    columns: (1fr, auto),
    align: (left, left),
    toprule,
    table.header([*Değer*], [*Durum*]),
    midrule,
    [Bit hızları, seviyeler, 4 bit gap, RZ biçimi], [Kaynakla doğrulandı @aim-api @aim-tutorial],
    [$Y$ ± 2.5 %, $X$ ± 5 %, rise/fall 1.5 ± 0.5 ve 10 ± 5 µs], [Kaynakla doğrulandı @aim-tutorial],
    [$X$ ve $Y$ ölçüm referansı (rampa başından rampa başına)], [Kaynakla doğrulandı (@tab:koordinat)],
    [HI-8591: $V_(1,"MAX")$ 6.5 V, $V_(N,"MIN")$ 2.5 V, nominal 6.0 / 3.3 V, $t_P$ 600 / 1000 ns, $t_"rr"$ 15 / 50 ns], [Datasheet @hi8591],
    [HI-8591: $V_(1,"MIN")$ 5.5 V, $V_(N,"MAX")$ 4.0 V], [Varsayım],
    [HI-8591: $t_P$ ve $t_"rr"$ MIN = 0], [Fiziksel alt sınır],
    [HI-8591 $t_P$'nin "eşik anı → çıkış %50" yorumu], [Yorum],
    [HI-8597: $V_"IL"$/$V_"IH"$, $V_"DIFF"$ 9–11 V, eğimler, $t_P$ 500 ns tipik], [Datasheet @hi8597],
    [HI-8597: $t_P$ MIN 200 / MAX 1000 ns, asimetri ±150 ns, $T_r$–$T_f$ köşe eşleşmesi], [Varsayım],
    [LVCMOS33 eşikleri; FPGA kenarı 3 ns], [Standart @jesd8c; kenar süresi varsayım],
    [$epsilon = 0.05$, glitch oranları, ±50 ppm], [Tasarım / test tercihi],
    botrule,
  ),
  caption: [Kullanılan değerlerin kaynak durumu.],
) <tab:kaynak-durum>

= Tam sayısal sonuçlar <ek:sayisal>

Aşağıdaki tablolar `data/sonuclar.json` dosyasından derleme sırasında üretilir. Satır adları, uygulamanın Config sekmesindeki ara hesap satırlarının adlarıyla aynıdır; böylece rapordaki bir değer uygulamada doğrudan bulunabilir.

#let rows-table(p, key, cap, lab) = {
  let d = D.at(p)
  [#figure(
    table(
      columns: (1fr, auto, auto, auto),
      align: (left, right, right, right),
      toprule,
      table.header([*Büyüklük*], [*MIN*], [*NOM*], [*MAX*]),
      midrule,
      ..d.at(key).map(r => (r.at(0), ..r.at(1).map(x => fmt(x)))).flatten(),
      botrule,
    ),
    caption: cap,
  ) #label(lab)]
}

#for (p, nm) in (("HS", "HS (100 kbps)"), ("LS", "LS (12.5 kbps)"), ("LSW", "LS (12–14.5 kbps)")) {
  rows-table(p, "rx_rows", [RX ara değerleri, #nm.], "tab:rx-" + p)
  let d = D.at(p)
  [#figure(
    table(
      columns: (1fr, auto, auto),
      align: (left, right, right),
      toprule,
      table.header([*Süre ($epsilon$ ve ppm dahil)*], [*µs*], [*clk*]),
      midrule,
      ..d.rx_dur.map(r => (r.at(0), fmt(r.at(1)), str(r.at(2)))).flatten(),
      botrule,
    ),
    caption: [RX süre sınırları, #nm.],
  ) #label("tab:dur-" + p)]
  rows-table(p, "tx_rows", [TX değerleri, #nm. Saat çevrimleri: Pulse #d.tx_clk.pulse, Null #d.tx_clk.null, Bit #d.tx_clk.bit, Gap #d.tx_clk.gap clk.], "tab:tx-" + p)
}

= Revizyon geçmişi ve yeniden üretim <ek:rev>

#figure(
  table(
    columns: (auto, auto, 1fr),
    align: (left, left, left),
    toprule,
    table.header([*Rev.*], [*Commit*], [*Değişiklik*]),
    midrule,
    [1], [`899397c`], [İlk sürüm. TX tek bit dalga formu HI-8597 Figure 2'ye göre %10 noktalarıyla hesaplandı; TX düz bölge formülleri %10 tanımına uyarlandı.],
    [2], [`c917cfe`], [RX $X$ referansı hatalı olarak geçişlerin %10 noktalarına alındı ($c_r = 0.1$, $c_f = 0.9$).],
    [3], [`430e282`], [@aim-tutorial s. 12 şekli vektör koordinatlarıyla yeniden incelendi; $X$ ve $Y$ rampa başlarından ölçülecek biçimde düzeltildi ($c_r = 0$, $c_f = 1$, "ARINC 429 Standart"). TX'e $X_"line"$ eklendi; 50 MHz preset'leri yeniden hesaplandı.],
    [4], [—], [Rapor Typst ile makale biçiminde yeniden yazıldı; şekiller vektör olarak yeniden üretildi. RX decoder'ının Null'ı ayrı bir pencereyle değil Bit penceresi üzerinden sınırladığı açıklandı (@sec:decoder, @fig:pn); türetilmiş Null değerlerinin yalnız glitch limiti ve kontrol amacıyla kullanıldığı belirtildi.],
    botrule,
  ),
  caption: [Revizyon geçmişi.],
) <tab:rev>

Rapor, şekiller ve sayısal veri şu komutla yeniden üretilir (Typst derleyicisi `pip install -r tools/elec_doc/requirements.txt` ile kurulur):

```
py tools/elec_doc/build_doc.py
```

Formül değişikliği saat çevrimi değerlerini de değiştiriyorsa ayrıca `vhdl/scripts/gen_axil_spec.py` ile `arinc429_ip.vhd` preset'leri ve `a429_presets_pkg.vhd` 50 MHz sabitleri güncellenmeli, Python, simülasyon ve formal testleri yeniden çalıştırılmalıdır.
