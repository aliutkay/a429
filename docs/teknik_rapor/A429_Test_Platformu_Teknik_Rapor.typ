// A429 test platformu teknik raporu — Typst kaynağı
// Derleme: py tools/elec_doc/build_doc.py [--shots]   (şekiller + veri + ekran görüntüleri + PDF)

#let D = json("data/sonuclar.json")
#let app = [A429 Tool]                 // uygulama adı: değiştirmek için yalnız bu satır güncellenir
#let title-short = [ARINC 429 Yapılandırılabilir Test Platformu]
#let rev = "Rev. 5"
#let rev-date = "30 Kasım 2026"

#set document(
  title: "ARINC 429 Arayüzlerinin Doğrulanması için Yapılandırılabilir Test Platformu",
  keywords: ("ARINC 429", "FPGA", "test IP", "zamanlama analizi", "senaryo tabanlı test"),
)
#set page(
  paper: "a4",
  margin: (x: 2.3cm, top: 2.6cm, bottom: 2.4cm),
  header: context {
    if counter(page).get().first() > 1 [
      #set text(8.5pt, fill: luma(90))
      #title-short #h(1fr) #app · Teknik Rapor · #rev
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
#show table: set par(justify: false)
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
// Uygulama ekran görüntüsü: ince çerçeve içinde
#let shot(file, w: 100%) = box(stroke: 0.5pt + luma(170), inset: 0pt, image("shots/" + file + ".png", width: w))

// ------------------------------------------------------------------ başlık bloğu
#align(center)[
  #v(0.3cm)
  #text(8.5pt, tracking: 1.5pt, fill: luma(90))[TEKNİK RAPOR]
  #v(0.35cm)
  #text(16.5pt, weight: "bold")[ARINC 429 Arayüzlerinin Doğrulanması için \ Yapılandırılabilir Test Platformu]
  #v(0.2cm)
  #text(11.5pt)[FPGA Tabanlı Test IP Çekirdeği, Bileşene Özgü Zamanlama Analizi \ ve Senaryo Tabanlı Test Yöntemi]
  #v(0.35cm)
  #text(10pt)[#rev · #rev-date]
]
#v(0.5cm)

#block(width: 100%, inset: (x: 1.0cm))[
  #set par(justify: true)
  #set text(9.8pt)
  #align(center)[*Özet*]
  #v(0.1em)
  ARINC 429 arayüzlerinin doğrulanmasında temel güçlük, standardın hat üzerinde tanımladığı zaman sınırları ile FPGA'nın hat alıcı entegresi üzerinden gözlediği sürelerin farklı olmasıdır. Kenar eğimleri, alıcı karar eşikleri, yayılım gecikmeleri ve saat çözünürlüğü nedeniyle, yüksek hızda 4.75–5.25 µs olan ½ bit time aralığı FPGA girişinde 1.72–7.76 µs aralığına genişleyebilmekte ve bu genişleme kullanılan bileşenlere göre değişmektedir. Standart değerlerine göre sabit yapılandırılmış test sistemleri bu nedenle ya uygun sinyalleri reddetmekte ya da hatalı sinyalleri kabul etmektedir; ayrıca bileşen veya test amacı değiştiğinde yeniden ve hataya açık bir elle hesap gerektirmektedir.

  Bu raporda, söz konusu problemi çözmek üzere geliştirilen ve iki bileşenden oluşan bir test platformu sunulmaktadır. *ARINC 429 Test IP çekirdeği*, üreticiden bağımsız VHDL ile geliştirilmiş, en çok on altı alıcı kanalı, bir verici kanalı ve verici geri okuma kanalı içeren bir FPGA çekirdeğidir; zamanlama ve gürültü sınırlarını çalışma sırasında yapılandırılabilir biçimde uygular, Null süresini ölçülen Pulse süresine bağlı olarak Bit penceresi üzerinden denetler, hataları sekiz fiziksel ve üç doğrulama sınıfında kaydeder ve her bitin süresini saat çevrimi çözünürlüğünde ölçer. *#app* uygulaması; alıcı entegre, FPGA, line driver ve ARINC hız profillerinden uçtan uca zamanlama sapması analizi ile bileşene özgü kabul sınırlarını türetir, bunları register değerlerine dönüştürerek çekirdeğe yükler, ölçüm kayıtlarını çözümler ve başarısız denetimlerde olası arıza nedenini raporlar. Aynı test senaryoları geri döngü, bağımsız referans cihaz, FPGA içinde otonom periyodik çalışma ve RTL eş-simülasyonu ortamlarında yürütülebilir.

  Önerilen platform; standarda uygun sinyalin reddedilmesini ve hatalı sinyalin kabul edilmesini hesapla sınırlandırmakta, bileşen değişikliğini yalnızca profil güncellemesine indirgemekte, her test ayarını kaynaklı formüllere kadar izlenebilir kılmakta, kabul, sınır, arıza enjeksiyonu ve periyodik sağlık testlerini tek bir ortamda toplamakta ve arıza kaynağının verici, alıcı, FPGA veya kablolama olarak ayrıştırılmasını sağlamaktadır.

  #v(0.3em)
  *Anahtar kelimeler:* ARINC 429, FPGA test IP çekirdeği, uçtan uca zamanlama sapması analizi, bileşene özgü kabul sınırları, senaryo tabanlı test, arıza teşhisi.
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
    $delta_"bit", delta_(1\/2)$, [$Y$ ve $X$ bağıl toleransları (0.025; 0.05)], [`bit_tol`, `half_tol`], [—],
    $t_r, t_f$, [Rise / Fall Time, %10–%90 aralığı], [`rise`, `fall`], [µs],
    $T_r, T_f$, [Tam rampa süresi (%0–%100), $T = t\/k$], [`Tr`, `Tf`], [µs],
    $k$, [%10–%90 aralığının tam rampaya oranı (0.8)], [`k`], [—],
    $A$, [Alıcı girişindeki diferansiyel genlik], [`amp_*`], [V],
    table.cell(colspan: 4)[_Alıcı (HI-8591) ve FPGA_],
    $V_1, V_N$, [One/Zero (latch set) ve Null (latch reset) eşikleri], [`v_one`, `v_null`], [V],
    $c_r, c_f$, [$X$ başlangıç ve bitiş noktalarının rampa üzerindeki konumu], [`cr`, `cf`], [—],
    $E_r, E_f$, [Yükselen / düşen kenar eşik sapması], [`redge`, `fedge`], [µs],
    $t_"PLH", t_"PHL"$, [Alıcı yayılım gecikmeleri], [`tplh`, `tphl`], [ns],
    $t_"rr", t_"fr"$, [Alıcı çıkışının %10–%90 geçiş süreleri], [`trr`, `tfr`], [ns],
    $v$, [FPGA giriş eşiğinin alıcı çıkış salınımına oranı], [`fv`], [—],
    $G_r, G_f$, [Eşik anından FPGA algılamasına kenar gecikmesi fonksiyonu], [`_edge`], [ns],
    $D_r, D_f$, [Seçilen köşedeki kenar gecikmeleri], [`drise`, `dfall`], [µs],
    $P, B, N$, [FPGA'da görülen Pulse, Bit ve Null süreleri], [`pulse`, `bit`, `null`], [µs],
    table.cell(colspan: 4)[_Saat ve sayaç_],
    $f, f_"lo", f_"hi"$, [Sistem saati ve ±ppm toleranslı uçları], [`clk_mhz`, `flo`, `fhi`], [MHz],
    $epsilon$, [Test toleransı (güvenlik payı)], [`err`], [—],
    $C$, [Saat çevrimi cinsinden sınır değeri], [`c[...]`], [clk],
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
= Giriş <sec:giris>

== Arka plan

ARINC 429, sivil ve askerî aviyonik sistemlerde ekipmanlar arası sayısal veri iletiminde yaygın olarak kullanılan bir standarttır @arinc429. Veri, ±10 V genlikli, sonlu eğimli kenarlara sahip, üç seviyeli bipolar RZ bir dalga formu ile iletilir. Standart, dalga formunun zaman parametrelerini toleranslarıyla birlikte tanımlar: yüksek hızda ½ bit time 5 µs ± %5, 1 bit time 10 µs ± %2.5 @aim-tutorial. Bir ARINC 429 arayüzünün doğrulanması iki koşulun gösterilmesini gerektirir: vericinin ürettiği sinyalin bu sınırlar içinde kaldığı ve alıcının sınır dışındaki sinyalleri güvenilir biçimde ayırt ettiği.

Bu raporda, söz konusu doğrulamayı farklı donanım yapılandırmaları ve farklı test amaçları için uyarlanabilir kılan bir test platformu sunulmaktadır. Platform iki bileşenden oluşur: FPGA üzerinde çalışan, çok kanallı alıcı ve verici yapısına sahip *ARINC 429 Test IP çekirdeği* ile bu çekirdeği yapılandıran, test senaryolarını yürüten ve sonuçları değerlendiren *#app* uygulaması.

== Problem tanımı

*Ölçüm düzlemi farkı.* ARINC 429'un zaman sınırları hat üzerinde tanımlıdır; FPGA ise hattaki analog sinyali değil, hat alıcı entegresinin ürettiği lojik darbeleri gözler. İki ölçüm düzlemi arasındaki fark dört etkiden kaynaklanır: sonlu eğimli kenarlar ile alıcı karar eşiklerinin kesişim anları, alıcı entegrenin yayılım gecikmeleri, FPGA giriş eşiğinin alıcı çıkış geçişi üzerindeki konumu ve FPGA saatinin sonlu çözünürlüğü ile toleransı. Bu etkilerin toplamı ihmal edilebilir düzeyde değildir: yüksek hızda 4.75–5.25 µs olan ½ bit time aralığı FPGA girişinde 1.72–7.76 µs aralığına, düşük hızda 38–42 µs olan aralık 20.6–55.5 µs aralığına genişleyebilmektedir (@sec:rx). Kabul sınırlarının doğrudan standart değerlerinden alınması standarda uygun bir vericinin reddedilmesine; sınırların deneysel olarak genişletilmesi ise hatalı sinyallerin kabul edilmesine yol açar.

*Bileşen bağımlılığı.* Doğru kabul sınırları; alıcı entegrenin eşik gerilimlerine, yayılım gecikmelerine ve çıkış geçiş sürelerine, FPGA'nın giriş standardına, sistem saati ile toleransına ve verici tarafında line driver'ın kenar eğimleri ile gecikmelerine bağlıdır. Bu bileşenlerden herhangi biri değiştiğinde sınırların yeniden belirlenmesi gerekir. Hesap çok sayıda en kötü durum koşulu, yuvarlama yönü ve ölçüm noktası yorumu içerir; bunlardan birinin hatalı seçilmesi sonucu doğrudan etkiler. Sabit yapılandırmalı bir test sistemi bu nedenle ya tek bir donanım yapılandırmasıyla sınırlı kalır ya da her değişiklikte doğrulanması güç bir elle hesap gerektirir.

*Test amaçlarının çeşitliliği.* Kabul testi standarda uygun her sinyalin kabul edildiğini; sınır testi alıcının kabul sınırının hemen içinde ve dışında doğru karar verdiğini; arıza enjeksiyonu testi ise parity hatası, word gap ihlali ve hız uyuşmazlığı gibi hata durumlarının her birinin doğru sınıflandırıldığını göstermelidir. Bu amaçlar farklı yapılandırmalar ve farklı beklenen sonuçlar gerektirir.

*Arıza kaynağının belirlenmesi.* Başarısız bir testin nedeni verici entegre, alıcı entegre, FPGA mantığı, kablolama (A/B hattının ters bağlanması, kopuk hat) veya test düzeneğinin kendisi olabilir. Yalnız geçti/kaldı bilgisi veren bir test bu kaynakları birbirinden ayırt edemez.

*Sürekli izleme gereksinimi.* Sistem entegrasyonu ve dayanıklılık testlerinde arayüzün uzun süreler boyunca, harici bir bilgisayara bağımlı olmadan izlenmesi ve ilk hatanın ayrıntılarıyla kaydedilmesi gerekir.

== Önerilen yaklaşım

Önerilen platform üç katmandan oluşur (@fig:akis):

- *Zamanlama analizi katmanı.* Alıcının kabul sınırları, uçtan uca zamanlama sapması analizi ile belirlenir: ARINC 429 hattı, alıcı entegre, FPGA giriş tamponu ve örnekleme saati, darbe kenarlarının zamanlamasında yol açtıkları sapma ile ayrı ayrı modellenir ve bu sapmalar en kötü durum koşullarında birleştirilir (@sec:rx, @sec:tx).
- *Test IP çekirdeği katmanı.* Türetilen sınırları çalışma sırasında uygulayan, hataları sınıflandıran, her bitin süresini ölçen ve kontrollü sinyal üreten FPGA çekirdeği (@sec:ip).
- *Uygulama katmanı.* Senaryoyu bileşen profillerinden oluşturan, çekirdeğe yükleyen, dört farklı ortamda yürüten ve sonuçlardan teşhis bilgisi üreten #app (@sec:app, @sec:senaryo).

#figure(
  image("fig/f11_senaryo_akisi.svg", width: 100%),
  caption: [Senaryo tabanlı test süreci: bileşen profillerinden ölçüm sonucuna ve sonuçtan senaryo iyileştirmesine.],
) <fig:akis>

== Çözülen problemler

#figure(
  table(
    columns: (auto, 1fr),
    align: (left, left),
    toprule,
    table.header([*Problem*], [*Platformdaki karşılığı*]),
    midrule,
    [Standarda uygun sinyalin reddedilmesi veya hatalı sinyalin kabulü], [Kabul sınırları, kullanılan bileşenlerin oluşturabileceği bütün sürelerin en kötü durum zarfından türetilir (@sec:rx)],
    [Bileşen değişikliğinde yeniden hesap gereksinimi], [Değişiklik yalnızca profil güncellemesi gerektirir; register değerleri ve ön ayarlar otomatik olarak yeniden üretilir (@sec:app-config)],
    [Test yapılandırmasının gerekçelendirilememesi], [Her register değeri, kaynağı belirtilmiş formüllere ve datasheet değerlerine kadar izlenebilir; formüller uygulamada görüntülenir (@fig:s-formul)],
    [Farklı test amaçları], [Kabul, sınır, arıza enjeksiyonu ve periyodik sağlık testleri aynı platformda yürütülür (@sec:senaryo)],
    [Arıza kaynağının belirlenememesi], [Hata sınıflandırması, bit düzeyinde ölçüm, hat durumu teşhisi ve referans cihazla bağımsız verici/alıcı testleri (@sec:ip-hata, @sec:app-kontrol, @sec:ballard)],
    [Sürekli izleme gereksinimi], [FPGA içinde bilgisayardan bağımsız periyodik test ve ilk hata kaydı (@sec:pcs)],
    [Donanım öncesi geliştirme], [Senaryoların RTL eş-simülasyonu ile geliştirilmesi ve doğrulanması (@sec:cosim)],
    botrule,
  ),
  caption: [Platformun ele aldığı problemler ve karşılıkları.],
) <tab:cozum>

== Katkılar

+ ARINC 429 ölçüm tanımlarının birincil kaynak şekli üzerinden doğrulanması ve alıcı/verici sinyal zinciri için kaynaklara dayalı bir uçtan uca zamanlama sapması modelinin oluşturulması.
+ Bu modeli bileşene özgü register değerlerine dönüştüren, izlenebilir ve otomatik bir hesaplama yönteminin geliştirilmesi.
+ Bu değerleri çalışma sırasında uygulayan, hataları sınıflandıran ve bit düzeyinde ölçüm yapan, üreticiden bağımsız bir test çekirdeğinin tasarlanması.
+ Aynı senaryoları geri döngü, referans cihaz, otonom ve simülasyon ortamlarında yürüten ve sonuçlardan teşhis bilgisi üreten bir uygulamanın geliştirilmesi.

== Raporun düzeni

@sec:arinc ARINC 429 fiziksel katmanının zaman tanımlarını ve ölçüm noktalarını, @sec:ip Test IP çekirdeğinin mimarisini ve alıcının süre denetim yöntemini, @sec:app #app uygulamasını ekran görüntüleriyle tanıtır. @sec:rx ve @sec:tx alıcı ve verici zamanlama sınırlarını türetir. @sec:senaryo analiz sonuçlarının test senaryolarına nasıl dönüştürüldüğünü ve yürütme ortamlarını açıklar. @sec:sonuc sonuçları, @sec:dogrulama doğrulama yöntemini, @sec:sinirlar platformun sınırlarını, @sec:degerlendirme genel değerlendirmeyi içerir.

Aksi belirtilmedikçe sayısal örnekler şu referans çalışma noktası içindir: *yüksek hız (100 kbps), $f = 50$ MHz, ±50 ppm, $epsilon = 0.05$, alıcı HI-8591, FPGA girişi LVCMOS33, line driver HI-8597.*

// ================================================================== 2 ARINC
= ARINC 429 fiziksel katman tanımları <sec:arinc>

== Bit hızı, seviyeler ve kodlama

ARINC 429 iki bit hızı tanımlar ve aynı hat üzerinde ikisinin birlikte kullanılmasına izin vermez @aim-tutorial. Veri, HIGH / NULL / LOW üç seviyeli bipolar Return-to-Zero (RZ) biçiminde kodlanır @arinc429: "1" biti ilk yarı periyotta HIGH, "0" biti LOW seviyesindedir ve her bit ikinci yarı periyotta NULL'a döner (@fig:rz). Her bitin NULL ile bitmesi sinyali kendinden saatli kılar. Word'ler arasında en az dört bit süresi NULL bulunur @aim-api. Standardın aslı @arinc429 ücretli ve telif korumalı olduğundan bu çalışmada değerler, standardı özetleyen @aim-tutorial ve @aim-api'den alınmıştır.

#figure(
  table(
    columns: (auto, 1fr, auto),
    align: (left, left, left),
    toprule,
    table.header([*Parametre*], [*Değer*], [*Kaynak*]),
    midrule,
    [Low Speed (LS)], [12.5 kbps; izinli aralık 12–14.5 kbps], [@aim-api, @aim-tutorial s. 11],
    [High Speed (HS)], [100 kbps ± %1], [@aim-api, @aim-tutorial s. 11],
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

Dalga formunun zaman parametreleri ve toleransları @aim-tutorial'in "Waveform Parameters" bölümünde (s. 12) tanımlanmıştır (@tab:dalga). HI-8597'nin eğim aralıkları (HS 1.0/1.5/2.0 µs, LS 5/10/15 µs) bu sınırlarla örtüşür @hi8597.

#figure(
  table(
    columns: (auto, auto, 1fr, 1fr),
    align: (left, center, left, left),
    toprule,
    table.header([*Parametre*], [*Sembol*], [*High Speed*], [*Low Speed*]),
    midrule,
    [Bit hızı], $R$, [100 kbps ± %1], [12–14.5 kbps ± %1],
    [1 bit time], $Y$, [10 µs ± %2.5], [$1\/R$ ± %2.5],
    [½ bit time], $X$, [5 µs ± %5], [$Y\/2$ ± %5],
    [Rise Time], $t_r$, [1.5 µs ± 0.5 µs], [10 µs ± 5 µs],
    [Fall Time], $t_f$, [1.5 µs ± 0.5 µs], [10 µs ± 5 µs],
    botrule,
  ),
  caption: [ARINC 429 dalga formu zaman parametreleri @aim-tutorial.],
) <tab:dalga>

== Ölçüm noktaları <sec:olcum>

Analizin en hassas girdisi, $X$ ve $Y$ sürelerinin dalga formunun hangi noktasından ölçüldüğüdür. @aim-tutorial s. 12'deki şekil vektörel çizimdir; çizgilerin koordinatları PDF'ten doğrudan okunarak ölçüm noktaları belirlenmiştir (@tab:koordinat). Rise ve Fall Time okları rampanın %10 ve %90 kesişimlerine, ½ bit time ve 1 bit time okları ise rampaların *başladığı köşelere* oturmaktadır.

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

%10–%90 tanımı yalnız Rise ve Fall Time için geçerlidir; $X$ ve $Y$ rampaların başlangıç köşelerinden ölçülür.

#figure(
  image("fig/f01_olcum_tanimlari.svg", width: 100%),
  caption: [ARINC 429 Standart ölçüm tanımları (@aim-tutorial s. 12 şeklinin ölçekli karşılığı, HS nominal). Kareler $X$ ve $Y$'nin referans noktalarını, daireler $t_r$ ve $t_f$'nin %10 / %90 noktalarını gösterir.],
) <fig:olcum>

// ================================================================== 3 IP
= ARINC 429 Test IP çekirdeği <sec:ip>

== Genel mimari

Test IP çekirdeği (`arinc429_ip`, sürüm 2.1.0), AXI4-Lite arayüzü üzerinden yapılandırılan ve okunan, tek saat alanında çalışan bir FPGA çekirdeğidir (@fig:ip). Çekirdek dört işlevsel bölümden oluşur:

- *Verici (TX) kanalı:* word üretimi, zamanlama ve hat sürme.
- *Verici geri okuma (TX BIT) kanalı:* verici hattını kart üzerindeki ayrı bir alıcı ile izleyen ve gönderilen her word'ü karşılaştıran kanal.
- *Alıcı (RX) kanalları:* sentez öncesinde 0 ile 16 arasında seçilebilen sayıda bağımsız alıcı.
- *Ortak bloklar:* reset senkronizörü ve bütün kayıtlarda ortak zaman tabanı olarak kullanılan 64 bit zaman damgası.

Bus arayüzü AXIL Studio aracı ile register haritasından otomatik üretilir; register haritasının tek kaynağı uygulama ile paylaşılan `a429/ipmap.py` dosyasıdır. Bu sayede donanım, uygulama ve simülatör her zaman aynı haritayı kullanır. Çekirdek, `IP_ID`, `IP_VERSION`, `CAPS`, `CAPS_MEM` ve `CLK_HZ` register'ları ile kimliğini, kanal sayısını, bellek derinliklerini ve üretildiği sistem saatini raporlar; uygulama bu bilgilerle kendini çekirdeğe uyarlar.

#figure(
  image("fig/f10_ip_mimari.svg", width: 100%),
  caption: [ARINC 429 Test IP çekirdeğinin blok yapısı.],
) <fig:ip>

== Yapılandırma kümeleri

Her alıcı ve verici kanalı üç yapılandırma kümesi arasında seçim yapar: sistem saatine göre hesaplanmış *yüksek hız (HS)* ve *düşük hız (LS)* ön ayarları ile register'lardan yazılan *kullanıcı tanımlı (Custom)* küme. Seçim `CFG.SEL` alanıyla yapılır ve `CFG.APPLY` darbesiyle uygulanır. Alıcı, yeni yapılandırmayı yalnızca word almıyorken kendi içine kopyalar; verici ise meşgulse isteği bekletir ve word bitince uygular. Böylece yapılandırma değişikliği yarım bir word'ü bozmaz. Etkin değerler `ACT_*` register'larından geri okunabilir; uygulama bu geri okuma ile kartta etkin olan yapılandırmanın beklenenle eşleştiğini doğrular (@fig:s-aktif).

#figure(
  table(
    columns: (auto, 1fr),
    align: (left, left),
    toprule,
    table.header([*Register*], [*Alanlar*]),
    midrule,
    [`RXn_CUST_PULSE`], [`MIN[15:0]`, `MAX[31:16]`: kabul edilen en kısa ve en uzun Pulse (clk)],
    [`RXn_CUST_BIT`], [`MIN[15:0]`, `MAX[31:16]`: kabul edilen en kısa ve en uzun Bit (clk)],
    [`RXn_CUST_NOISE`], [`PULSE_ERR[15:0]`, `NULL_ERR[31:16]`: faz başına izin verilen glitch süresi (clk)],
    [`RXn_CUST_FILTER`], [`GLITCH_SIZE[15:0]`: glitch filtre boyutu, `GAP_ERR[31:16]`: gap gürültü sınırı (clk)],
    [`TX_CUST_TIMING`], [`PULSE_DUR[15:0]`, `NULL_DUR[31:16]`: vericinin ürettiği Pulse ve Null süreleri (clk)],
    [`RXn_CFG`, `TX_CFG`], [`SEL[1:0]`: HS / LS / Custom seçimi, `APPLY[4]`: uygulama darbesi],
    botrule,
  ),
  caption: [Zamanlama ile ilgili başlıca yapılandırma register'ları.],
) <tab:reg>

== Alıcı kanalı ve süre denetimi <sec:decoder>

Alıcı kanalında sinyal sırasıyla senkronizör, glitch filtresi, decoder ve kayıt birimi (logger) üzerinden geçer. Senkronizör ve glitch filtresi her kenarı aynı sabit süre kadar geciktirdiğinden, decoder'ın ölçtüğü süreler hattaki sürelerle aynı kalır. Glitch filtresi, kararlı bir hat durumunda hattın glitch'li kaldığı toplam süreyi saat çevrimi cinsinden tutar; bu değer faza göre Pulse, Null veya gap gürültü sınırıyla karşılaştırılır.

Decoder her bit için tek bir sayaç (`bit_cnt`) tutar. Sayaç pulse'ın ilk saat çevriminde başlar ve null fazında sıfırlanmadan saymaya devam eder; bir sonraki pulse geldiğinde sayaç doğrudan bit süresini gösterir. Decoder'a yüklenen süre sınırları yalnızca dört tanedir: `min_pulse`, `max_pulse`, `min_bit` ve `max_bit` (@tab:decoder). Null fazı için ayrı bir süre sınırı bulunmaz.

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
    [Null (bit 31 sonrası)], [≥ 4 · `min_bit` NULL], [Word tamamlanır; gap ölçülür],
    botrule,
  ),
  caption: [Alıcı decoder'ının süre denetimleri.],
) <tab:decoder>

Ölçülen pulse süresi $p$ ve null süresi $n$ (saat çevrimi) ile gösterilirse, bir bitin kabul koşulu şudur:

$ C_"minP" <= p <= C_"maxP", quad quad C_"minB" <= p + n <= C_"maxB" $ <eq:kabul>

Buradan null için ölçülen pulse'a bağlı bir sınır elde edilir:

$ C_"minB" - p <= n <= C_"maxB" - p $ <eq:nullsinir>

Pulse uzadıkça null için kalan pay aynı ölçüde daralır; bitin toplam süresi ise her durumda ARINC 429'un ±%2.5'lik $Y$ toleransından türetilen sınırla denetlenir. Bu yaklaşım ARINC 429'un bit tanımıyla (@eq:xy) doğrudan tutarlıdır: standart $X$ ve $Y$'yi sınırlar, null süresini ayrıca sınırlamaz. Çekirdeğin birim testleri, sınır değerlerinin tam değerinde kabul edildiğini ve bir saat çevrimi dışında reddedildiğini doğrulamaktadır.

@fig:pn kabul bölgesini $(P, N)$ düzleminde gösterir. Mavi paralelkenar decoder'ın kabul bölgesi, koyu bant ARINC 429 ve alıcı zincirinin fiziksel olarak üretebileceği $(P, N)$ çiftleridir. Kesikli dikdörtgen, null için sabit bir pencere kullanılsaydı oluşacak bölgedir; bu pencere fiziksel bandı kapsar, ancak köşelerinde toplam bit süresi standart dışı olan çiftleri de kabul eder. Bit tabanlı denetim bu köşeleri dışarıda bırakır.

#figure(
  image("fig/f08_pulse_null_bolgesi.svg", width: 100%),
  caption: [Pulse–Null kabul bölgesi (50 MHz). Decoder bölgesi @eq:kabul'den, fiziksel zarf @eq:pulse ve @eq:null'dan elde edilmiştir. Sabit Null penceresi yalnız karşılaştırma amacıyla çizilmiştir.],
) <fig:pn>

Bit 31'in sonu hattan ayırt edilemez, çünkü bu bitin null'u doğrudan word gap'e karışır. Decoder bu bitin bitişini, bit 31'in pulse süresi ile bit 30'un null süresinin toplamı olarak tahmin eder ve tahmini $[C_"minB", C_"maxB"]$ aralığına sınırlar; gap ölçümü bu tahmini bitişten başlar.

Kayıt birimi, geçerli her word'ü, her hatayı ve her bitin ölçümünü olayın oluştuğu saat çevriminde dairesel belleklere yazar. Kayıt birimi reset sonrasında kapalıdır (`CTRL.ENABLE = 0`); `FREEZE` ve `GLOBAL_FREEZE` ile dondurulabilir, donduğu sürede atılan kayıtlar `DROP_CNT` ile sayılır. Bellekler otomatik artan okuma işaretçileriyle blok halinde okunur.

== Hata sınıflandırması ve kayıt biçimleri <sec:ip-hata>

Hatalar bit maskesi biçiminde kodlanır; aynı saat çevriminde birden fazla kaynak hata verirse kod bitleri birleştirilir ve hiçbir hata kaybolmaz (@tab:hata).

#figure(
  table(
    columns: (auto, auto, auto, 1fr),
    align: (center, left, left, left),
    toprule,
    table.header([*Bit*], [*Kod*], [*Kaynak*], [*Anlamı*]),
    midrule,
    [0], [`BUS_FAULT`], [decoder], [Hat geçersiz `11` durumunda],
    [1], [`NOISE_VIOLATION`], [decoder], [Fazdaki glitch süresi sınırı aştı],
    [2], [`GAP_VIOLATION`], [decoder], [Word'ler arası gap 4 bitten kısa],
    [3], [`BIT_EARLY`], [decoder], [Bit süresi `MIN_BIT`'ten kısa],
    [4], [`PULSE_GLITCH`], [decoder], [Pulse `MIN_PULSE`'tan kısa veya polarite değişti],
    [5], [`PULSE_STUCK`], [decoder], [Pulse `MAX_PULSE`'ı aştı],
    [6], [`BIT_TIMEOUT`], [decoder], [Bit `MAX_BIT` içinde tamamlanmadı],
    [7], [`PARITY`], [decoder], [Parity hatası; word geçerli sayılmaz],
    [8], [`WORD_MISMATCH`], [checker], [Geri okunan word gönderilenden farklı],
    [9], [`NO_ECHO`], [checker], [Gönderilen word zaman aşımı içinde alınmadı],
    [10], [`UNEXPECTED_WORD`], [checker], [Beklenmeyen word alındı],
    botrule,
  ),
  caption: [Hata kodları. Bit 0–7 her alıcı kanalında, bit 8–10 yalnız TX BIT kanalında üretilir.],
) <tab:hata>

Her kayıt türü 64 bit zaman damgası içerir (@tab:kayit). Word kaydı, word'den önceki gap süresini ve gap'teki gürültüyü; hata kaydı, hatanın oluştuğu bit konumunu ve hataya ilişkin süre ya da word değerini; Bit Diagnostic kaydı ise her bitin Pulse ve Null süresi ile her iki fazdaki glitch süresini taşır. Bu kayıtlar, hat üzerindeki zamanlamanın harici bir ölçüm cihazı gerektirmeden bit bit incelenmesini sağlar.

#figure(
  table(
    columns: (auto, auto, 1fr),
    align: (left, right, left),
    toprule,
    table.header([*Kayıt*], [*Genişlik*], [*İçerik*]),
    midrule,
    [Word], [144 bit], [zaman damgası · word · önceki gap süresi · gap gürültüsü],
    [Error], [128 bit], [zaman damgası · hata kodu · konum (bit no, 32 = gap) · veri],
    [Bit Diagnostic], [64 bit], [Pulse süresi · Pulse glitch · Null süresi · Null glitch (clk)],
    botrule,
  ),
  caption: [Kayıt biçimleri.],
) <tab:kayit>

== Verici kanalı

Verici kanalı üç seçiciyle yapılandırılır. Word kaynağı, word alanlarından (Label, SDI, Data, SSM) ve seçilebilir parity türünden word oluşturan *Word Builder* ya da doğrudan 32 bit değerdir. Gönderim tetiği, başlangıç gecikmesi, word'ler arası süre ve word sayısı ayarlanabilen *Scheduler* ya da tek gönderim komutudur. Hattı süren blok ise Pulse, Null ve gap sürelerini saat çevrimi doğruluğunda üreten *Word Transmitter* ya da hattı doğrudan HIGH, LOW, NULL veya yüksek empedans durumuna zorlayan *hat override* işlevidir. Even parity seçimi, kısa gap süresi ve hatalı hız ayarı ile bilinçli olarak hatalı sinyal üretilebilir; bu özellikler sınır ve arıza enjeksiyonu senaryolarının temelini oluşturur (@sec:senaryo).

#figure(
  table(
    columns: (1fr, auto),
    align: (left, left),
    toprule,
    table.header([*Büyüklük*], [*Hatta (clk)*]),
    midrule,
    [Pulse / Null], [tam `PULSE_DUR` / `NULL_DUR`],
    [Word'ler arası NULL (sürekli gönderim)], [`NULL_DUR + GAP_DUR`],
    [Word'ler arası NULL (Scheduler)], [`NULL_DUR + GAP_DUR + INTER_WORD_GAP`],
    [Scheduler periyodu], [`32 × (PULSE_DUR + NULL_DUR) + GAP_DUR + INTER_WORD_GAP`],
    botrule,
  ),
  caption: [Vericinin saat çevrimi doğruluğundaki zamanlaması.],
) <tab:tx-zaman>

== Verici geri okuma (TX BIT)

TX BIT kanalı, verici hattını kart üzerindeki ayrı bir hat alıcısı ile izleyen bir alıcı kanalıdır. Vericinin gönderdiği her word, gönderimin başladığı anda bir FIFO'ya alınır; TX BIT alıcısından gelen her geçerli word FIFO başıyla karşılaştırılır. Uyuşmazlık, zaman aşımı ve beklenmeyen word durumları ayrı hata kodlarıyla kaydedilir (@tab:hata). Böylece verici zincirinin (FPGA, line driver ve hat) doğru çalıştığı, harici bir cihaz gerekmeden ve sürekli olarak izlenebilir.

== Taşınabilirlik, kaynak kullanımı ve doğrulama

Çekirdek, VHDL-93 ve VHDL-2008 ile derlenen, üretici kütüphanesi veya primitive içermeyen bir yapıdadır. Bellekler standart çıkarım şablonuyla yazılmıştır ve AMD Vivado, Intel Quartus ve Synplify (Microchip Libero) için bellek türü öznitelikleri birlikte bulunur. Davranış başlangıç değerine değil yalnızca reset'e dayanır. Kanal sayısı, bellek derinlikleri, Bit Diagnostic belleği ve sistem saati üretim betiğiyle (`gen_axil_spec.py`) belirlenir; HS ve LS ön ayarları seçilen saat frekansına göre aynı hesap motoruyla yeniden hesaplanır.

#figure(
  table(
    columns: (1fr, auto, auto, auto, auto),
    align: (left, right, right, right, right),
    toprule,
    table.header([*Yapılandırma*], [*LUT*], [*FF*], [*BRAM36*], [*LUTRAM*]),
    midrule,
    [1 RX + TX + TX BIT, varsayılan derinlikler], [3319], [3146], [10], [66],
    botrule,
  ),
  caption: [Kaynak kullanımı (AMD Vivado 2025.2, xc7a100t-1, yerleşim sonrası). 50 MHz hedefinde zamanlama kapanır.],
) <tab:kaynak>

Çekirdeğin işlevsel doğruluğu 20 VHDL birim/entegrasyon testbench'i (VHDL-93 ve VHDL-2008), AXI4-Lite arayüz testbench'i, sentezlenmiş netlist üzerinde TX → RX geri döngü testi ve 13 biçimsel (formal) ispat ile doğrulanmıştır. Biçimsel ispatlar; Word Builder'ın bütün girişler için doğruluğunu, kayıt biriminin dondurma ve reset sırasında belleğe yazmamasını ve hata bitlerini kaybetmemesini, vericinin geçersiz `11` hat durumunu hiçbir koşulda üretmemesini kapsar.

// ================================================================== 4 UYGULAMA
= #app uygulaması <sec:app>

== Çalışma modları

#app, AXIL Studio Debug Bridge üzerinden çekirdeğe erişen bir masaüstü uygulamasıdır. Seri bağlantı ve register erişimi Debug Bridge tarafından sağlanır; uygulama kendi seri portunu açmaz. Dört çalışma modu bulunur:

- *Bağlı mod:* Debug Bridge üzerinden gerçek donanıma erişim.
- *Çevrimdışı mod:* yalnız yapılandırma analizi ve kayıtlı ölçümlerin incelenmesi.
- *Simülatör modu:* çekirdeğin register davranışını taklit eden dahili simülatörle, donanım gerektirmeden arayüzün kullanımı. Bu rapordaki ekran görüntüleri bu modda, simülatörün ürettiği örnek verilerle elde edilmiştir.
- *RTL eş-simülasyon modu:* uygulamanın çekirdeğin gerçek RTL modeline bağlanması (@sec:cosim).

Uygulama beş sekmeden oluşur: *Config* (yapılandırma ve analiz), *Kontrol* (yükleme, okuma ve canlı verici kontrolü), *RX Okunan Veriler* (ölçüm kayıtlarının çözümlenmesi), *TX Gönderilen Veriler* (gönderim geçmişi ve verici geri okuma) ve *Test* (otomatik test senaryoları).

== Yapılandırma ve analiz <sec:app-config>

Config sekmesi (@fig:s-config), test senaryosunun bileşen profillerinden oluşturulduğu ve zamanlama analizinin yürütüldüğü ekrandır. Sol panelde sistem saati ve toleransı, alıcı için ARINC hız profili, alıcı entegre ve FPGA giriş standardı, test toleransı ve glitch filtresi ayarları; verici için ARINC hız profili, line driver ve FPGA çıkış standardı seçilir. Her değişiklikte analiz yeniden yürütülür; sağ panelde tutarlılık denetimlerinin sonuçları ve hesaplanan register değerleri, Debug Bridge'deki fiziksel register adları ve adresleriyle birlikte listelenir.

#figure(
  shot("s01_config_rx_kontroller"),
  caption: [Config sekmesi: bileşen profilleri (sol), RX tutarlılık denetimleri ve hesaplanan RX register değerleri (sağ).],
) <fig:s-config>

Her bileşen profili ayrı bir düzenleme penceresinden tanımlanır (@fig:s-profil). ARINC profilleri bit hızı aralığını, bit ve ½ bit toleranslarını, kenar eğimlerini ve alıcı girişindeki genlik aralığını; alıcı entegre profili eşik gerilimlerini, yayılım gecikmelerini, çıkış geçiş sürelerini ve besleme aralığını içerir. ½ bit time ölçüm referansı da bu pencerede seçilir (@sec:xref). Yeni bir bileşen yalnızca datasheet değerlerinin bu pencerelere girilmesiyle tanımlanır.

#figure(
  grid(columns: 1, row-gutter: 6pt,
    shot("s07_dlg_arinc_profilleri"),
    grid(columns: (1fr, 1fr), column-gutter: 6pt, shot("s08_dlg_alici_entegre"), shot("s11_dlg_line_driver")),
  ),
  caption: [Bileşen profilleri: ARINC hız profilleri ve ½ bit time ölçüm referansı (üstte), alıcı entegre profili (altta solda) ve line driver profili (altta sağda).],
) <fig:s-profil>

Analizin bütün ara sonuçları MIN / NOM / MAX köşeleri için ayrı bir sekmede listelenir (@fig:s-ara). Bir satıra çift tıklandığında, o değerin formülü, sembollerin tanımları ve sayısal sonucu bir pencerede gösterilir (@fig:s-formul). Böylece her register değerinin nasıl elde edildiği uygulama içinden izlenebilir; bu, test ayarlarının gözden geçirme ve onay süreçlerinde gerekçelendirilmesini sağlar.

#figure(
  shot("s02_config_rx_ara_hesaplar"),
  caption: [Zamanlama analizinin ara sonuçları: eşik sapmaları, kenar gecikmeleri ve FPGA'da görülen süreler.],
) <fig:s-ara>

#figure(
  grid(columns: (1fr, 1fr), column-gutter: 6pt, shot("s04_formul_pulse"), shot("s05_formul_esik")),
  caption: [Formül pencereleri: FPGA'da görülen Pulse süresi (solda) ve yükselen kenar eşik sapması (sağda).],
) <fig:s-formul>

Verici tarafında aynı ekran, FPGA çıkışından line driver üzerinden hatta kadar olan zincirin analizini ve verici register değerlerini gösterir (@fig:s-tx).

#figure(
  shot("s06_config_tx"),
  caption: [Config sekmesi, TX: verici tutarlılık denetimleri ve TX register değerleri.],
) <fig:s-tx>

== Grafiksel analiz

Tek bit analizi grafikleri, analog giriş rampasını, alıcı eşiklerini, eşik kesişim anlarını ve FPGA'da görülen darbeyi MIN, NOM ve MAX köşeleri için birlikte gösterir (@fig:s-tekbit). Grafik; ½ bit time'ın ölçüm noktalarını, Rise ve Fall Time aralıklarını ve gecikmeleri ölçü oklarıyla işaretler, en alt satırda ise fiziksel Pulse süresi ile test toleransı ve saat toleransı eklenmiş register değerini karşılaştırır. Verici için de aynı biçimde FPGA çıkışı ile line driver çıkışı birlikte çizilir.

#figure(
  grid(columns: 1, row-gutter: 6pt, shot("s12_grafik_rx_tek_bit_min"), shot("s15_grafik_tx_tek_bit")),
  caption: [Tek bit analizi: RX, $P_"min"$ köşesi (üstte) ve TX, nominal köşe (altta).],
) <fig:s-tekbit>

== Kontrol ve çekirdek durumu <sec:app-kontrol>

Kontrol sekmesi (@fig:s-kontrol), yapılandırmanın çekirdeğe yüklendiği, ölçüm kayıtlarının okunduğu ve vericinin canlı olarak kontrol edildiği ekrandır. Alıcı yapılandırması gönderildikten sonra geri okunarak doğrulanır; kartta etkin olan yapılandırma, beklenen yapılandırmayla alan alan karşılaştırılır (@fig:s-aktif).

#figure(
  shot("s17_kontrol"),
  caption: [Kontrol sekmesi: RX kanal kontrolü ve okuma kapsamı (solda), TX canlı kontrolü (sağda) ve işlem günlüğü.],
) <fig:s-kontrol>

*Çekirdek durumu denetimi* (@fig:s-ip), alıcı veya verici kanalının hiç kayıt tutmamasına ya da hata vermemesine yol açabilecek durumları karttan okuyarak listeler ve tek tıkla düzeltir. Denetlenen durumlar şunlardır:

- *Kayıt birimi durumu:* kayıt biriminin kapalı veya dondurulmuş olması.
- *Hat durumu:* hattın sürekli geçersiz durumda kalması (alıcı çıkışının ters bağlanması, pull-up veya besleme eksikliği), decoder'ın senkronizasyon beklemesi ve hatta hiç aktivite olmaması.
- *Uyumluluk:* çekirdek sürümünün ve saat frekansının uygulamayla uyumu, verici bit süresinin alıcı kabul aralığında olması ve vericinin hat override modunda bırakılmış olması.

#figure(
  shot("s19_ip_durumu", w: 82%),
  caption: [Çekirdek durumu denetimi: reset sonrası varsayılan durumda kayıt birimlerinin kapalı olduğu tespit edilmiş ve tek tıkla düzeltme önerilmiştir.],
) <fig:s-ip>

#figure(
  shot("s18_aktif_rx_config", w: 85%),
  caption: [Kartta etkin alıcı yapılandırmasının beklenen değerlerle karşılaştırılması.],
) <fig:s-aktif>

== Ölçüm kayıtlarının çözümlenmesi

Okunan kayıtlar RX Okunan Veriler sekmesinde beş görünümde çözümlenir. *Word listesi* (@fig:s-word); her word'ün zaman damgasını, önceki word'den geçen süreyi, Label, SDI, Data, SSM ve parity alanlarını, gap süresini ve gap gürültüsünü listeler. Her hücre güncel yapılandırmadan alınan sınırlarla karşılaştırılarak geçti (yeşil) veya kaldı (kırmızı) olarak işaretlenir; hücrenin üzerine gelindiğinde değerlendirmenin gerekçesi gösterilir.

#figure(
  shot("s20_rx_word_listesi"),
  caption: [Word listesi: alınan word'lerin alanları, zamanlaması ve geçti/kaldı değerlendirmesi.],
) <fig:s-word>

*Word dalga formu* (@fig:s-dalga), seçilen word'ü Bit Diagnostic kayıtlarındaki ölçülen sürelerle, alan sınırları (Label, SDI, Data, SSM, Parity) ve her bitin Pulse/Null süresiyle birlikte mantık analizörü görünümünde çizer. *Bit Diagnostic* görünümü (@fig:s-bit) her bitin Pulse, Null ve Bit süresini ve her fazdaki glitch süresini listeler.

#figure(
  shot("s21_rx_word_dalga"),
  caption: [Word dalga formu: Bit Diagnostic kayıtlarından ölçülen sürelerle çizilmiş word ve alan sınırları.],
) <fig:s-dalga>

#figure(
  shot("s22_rx_bit_diagnostic"),
  caption: [Bit Diagnostic: her bitin ölçülen Pulse, Null ve Bit süreleri ile glitch süreleri.],
) <fig:s-bit>

*Hata listesi* (@fig:s-hata) her hatanın zaman damgasını, türünü, oluştuğu bit konumunu ve verisini; *İstatistik* görünümü ise toplam word ve hata sayılarını, hata oranını, bellek doluluğunu ve okumanın tutarlılık denetimlerini gösterir.

#figure(
  grid(columns: (1fr, 1fr), column-gutter: 6pt, shot("s23_rx_error_listesi"), shot("s24_rx_istatistik")),
  caption: [Hata listesi (solda) ve istatistik ile okuma tutarlılığı denetimleri (sağda).],
) <fig:s-hata>

== Verici kontrolü ve geri okuma

TX canlı kontrol paneli (@fig:s-txcanli); word'ün alanlardan veya doğrudan 32 bit olarak oluşturulmasını, parity türünün seçilmesini, Scheduler'ın başlangıç gecikmesi, periyot ve word sayısıyla başlatılmasını ve hattın HIGH, NULL, LOW veya yüksek empedans durumuna zorlanmasını sağlar. Gönderim geçmişi ve TX BIT kanalının sayaçları TX Gönderilen Veriler sekmesinde izlenir (@fig:s-txgonder).

#figure(
  shot("s25_tx_canli_kontrol"),
  caption: [TX canlı kontrolü: word oluşturucu, Scheduler ve hat override.],
) <fig:s-txcanli>

#figure(
  shot("s26_tx_gonderilen"),
  caption: [TX Gönderilen Veriler: gönderim geçmişi ve TX BIT (verici geri okuma) sayaçları.],
) <fig:s-txgonder>

== Proje ve kayıt dosyaları

Yapılandırma, bütün ölçüm oturumları ve gönderim geçmişi tek bir proje dosyasında (`.a429proj`) saklanır; yapılandırma (`.a429cfg`) ve tek ölçüm oturumu (`.a429read`) ayrıca dışa aktarılabilir. Test sonuçları metin veya JSON raporu olarak kaydedilir. Böylece bir test senaryosu, tüm ayarları ve sonuçlarıyla birlikte arşivlenebilir ve yeniden yürütülebilir.

// ================================================================== 5 RX
= Alıcı zamanlama analizi <sec:rx>

Bu bölümde, alıcı decoder'ına yüklenen Pulse ve Bit sınırları uçtan uca zamanlama sapması analiziyle türetilir. Analiz sinyal zincirini dört kaynakta inceler (@fig:zincir): eşik sapması, kenar gecikmesi, FPGA giriş eşiği ve saat kuantalaması. Her aşamanın sonuçları uygulamada ara hesaplar ve formül pencereleri olarak görüntülenir (@fig:s-ara, @fig:s-formul).

#figure(
  image("fig/f03_sinyal_zinciri.svg", width: 100%),
  caption: [ARINC 429 hattından RX decoder'ına sinyal zinciri ve her aşamanın süreye katkısı.],
) <fig:zincir>

== Model varsayımları <sec:varsayim>

/ V1 — Doğrusal rampa: Hat kenarları doğrusal kabul edilir. Gerçek kenar RC karakterli olabilir; %10–%90 tanımı bu farkı sınırlar.
/ V2 — Rampa oranı: Doğrusal bir rampada %10–%90 aralığı tam rampanın $k = 0.8$'idir. Bu nedenle tam rampa süreleri $T_r = t_r \/ k$ ve $T_f = t_f \/ k$'dır; HS nominal için $T_r = 1.5 \/ 0.8 = 1.875$ µs.
/ V3 — Kablo: Hat uzunluğu, stub ve alıcı sayısı ayrıca modellenmez; etkileri $A_"MIN"…A_"MAX"$ = 6.5…13 V genlik aralığı ve eğim toleransıyla kapsanır.
/ V4 — En kötü durum: Her süre için üç senaryo hesaplanır: bütün etkilerin darbeyi kısalttığı $P_"min"$, tipik değerlerin kullanıldığı NOM ve bütün etkilerin darbeyi uzattığı $P_"max"$.

== Bit ve ½ bit sınırları

Standardın izin verdiği en kısa ve en uzun $Y$ ve $X$ süreleri, bit hızı aralığının uçlarından ve bağıl toleranslardan elde edilir ($R$ kbps cinsinden olduğundan $1000\/R$ süreyi µs olarak verir):

$ T_("bit,MIN") = 1000 / R_"MAX" (1 - delta_"bit"), quad T_("bit,NOM") = 1000 / R_"NOM", quad T_("bit,MAX") = 1000 / R_"MIN" (1 + delta_"bit") $ <eq:tbit>

$ T_(1\/2,"MIN") = 1000 / (2 R_"MAX") (1 - delta_(1\/2)), quad T_(1\/2,"NOM") = T_("bit,NOM") / 2, quad T_(1\/2,"MAX") = 1000 / (2 R_"MIN") (1 + delta_(1\/2)) $ <eq:thalf>

En yüksek hız MIN sınırına, en düşük hız MAX sınırına yazılır; çünkü LS profilinde (12–14.5 kbps) alıcı aralıktaki her hızı kabul etmek zorundadır. ±%1'lik hız toleransı ayrıca eklenmez: HS'te 100 kbps ± %1 bit süresini 9.90–10.10 µs yapar ve bu aralık ±%2.5'lik $Y$ sınırının (9.75–10.25 µs) içindedir. LS'te 12–14.5 kbps ± %1, 68.28–84.18 µs'ye karşılık gelir ve 12–14.5k profilinin sınırları (67.24–85.42 µs) tarafından kapsanır.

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
  caption: [Bit ve ½ bit sınırları (µs).],
) <tab:tbit>

== $X$ referansının seçimi <sec:xref>

Eşik sapmasının hesabı, $X$'in rampa üzerinde nerede başlayıp bittiğine bağlıdır. Bu bilgi iki katsayıyla ifade edilir: $c_r$, $X$'in başladığı noktanın yükselen rampa üzerindeki konumu (tam rampanın oranı olarak); $c_f$, $X$'in bittiği noktanın düşen geçişteki seviyesi ($A$'ya oranı). Uygulama iki seçenek sunar (@tab:cref). Varsayılan *ARINC 429 Standart* seçeneği @sec:olcum'deki tanımın doğrudan karşılığıdır.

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

== Eşik sapması <sec:esik>

Zaman başlangıcı yükselen rampanın başı ($t_(R 0) = 0$) alınsın. Giriş $T_r$ sürede 0'dan $A$'ya doğrusal olarak yükselir; alıcının One/Zero kararını verdiği an girişin $V_1$'i geçtiği andır:

$ t_"on" = V_1 / A dot T_r = V_1 / A dot t_r / k $ <eq:ton>

*Yükselen kenar.* $X$, $c_r T_r$ anında başlar; alıcı darbeyi bu noktadan $(V_1\/A - c_r) T_r$ sonra başlatır ve darbe bu kadar kısalır. *Düşen kenar.* $X$, düşen geçişin $c_f$ seviyesinde biter; düşen rampa bu noktadan $(1 - c_f) T_f$ önce başlar. Giriş $V_N$'nin altına rampa başından $(1 - V_N\/A) T_f$ sonra iner; bu an $X$'in bitişinden $(c_f - V_N\/A) T_f$ sonradır ve darbe bu kadar uzar:

$ x = V_1 / A - c_r, quad E_r = -x dot t_r / k ; quad quad y = c_f - V_N / A, quad E_f = y dot t_f / k $ <eq:esik>

ARINC 429 Standart tanımında ($c_r = 0$, $c_f = 1$) @eq:esik şu biçime indirgenir:

$ E_r = - V_1 / A dot t_r / k, quad quad E_f = (1 - V_N / A) dot t_f / k $ <eq:esik-std>

Yani $|E_r|$ yükselen rampa başından $V_1$ eşiğine kadar, $E_f$ ise düşen rampa başından $V_N$ eşiğine kadar geçen süredir (@fig:esik-hs).

*En kötü köşeler.* $P_"min"$ için $x$ en büyük, $y$ en küçük seçilir; $P_"max"$ için tersi. Eğim için her iki uç denenir ve darbeyi en çok kısaltan veya uzatan sonuç alınır; böylece $x$ veya $y$'nin işareti ne olursa olsun doğru uç seçilmiş olur (@tab:kose). HI-8591'in parametreleri @tab:hi8591'de, HS için sayısal çözüm @tab:esik-hs'de verilmiştir.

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
  caption: [Eşik sapmasında en kötü köşelerin seçimi. NOM'da $A = 10$ V kullanılır @hi8591.],
) <tab:kose>

#figure(
  table(
    columns: (auto, auto, auto, auto, 1fr),
    align: (left, center, center, center, left),
    toprule,
    table.header([*Parametre*], [*MIN*], [*NOM*], [*MAX*], [*Kaynak / durum*]),
    midrule,
    [$V_1$ (V)], [5.5], [6.0], [*6.5*], [NOM ve MAX @hi8591 s. 1–2 (MAX garanti); MIN varsayım],
    [$V_N$ (V)], [*2.5*], [3.3], [4.0], [NOM ve MIN @hi8591 s. 1–2 (MIN garanti); MAX varsayım],
    [$t_"PLH"$, $t_"PHL"$ (ns)], [0], [600], [*1000*], [@hi8591 s. 4 (VCC 3.3 V ± %10); MIN fiziksel alt sınır],
    [$t_"rr"$, $t_"fr"$ (ns)], [0], [15], [*50*], [@hi8591 s. 4, %10–%90, $C_L = 50$ pF],
    [VCC (V)], [2.97], [3.3], [3.63], [@hi8591, "3.3 V ± 10 %"],
    [VOH#sub[MIN] / VOL#sub[MAX] (V)], [2.4 / 0.4], [], [], [@hi8591 VOH2 / VOL2],
    botrule,
  ),
  caption: [HI-8591 alıcı parametreleri. Kalın değerler datasheet garantisidir. Varsayılan köşelerde $V_1 - V_N$ farkı 2.5 V ve 3.0 V olup datasheet'teki en az 2 V histerezisle çelişmez.],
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
  caption: [HS eşik sapması, ARINC 429 Standart ($c_r = 0$, $c_f = 1$).],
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

LVCMOS33 @jesd8c için $v_"low" = 0.8\/3.63 = 0.22039$, $v_"NOM" = 1.4\/3.3 = 0.42424$ ve $v_"high" = 2.0\/2.97 = 0.67340$'tır. $P_"min"$'de her iki kenarda aynı fiziksel eşik ($v_"high"$) kullanılır: yükselen kenar geç, düşen kenar erken algılanır. $P_"max"$'ta $v_"low"$ kullanılır.

== Kenar gecikmesi

@hi8591 Figure 3, $t_"PLH"$ ve $t_"PHL"$'yi diferansiyel giriş kenarından çıkış kenarına kadar tanımlar, ancak yüzde seviyesi belirtmez. Model bu gecikmeyi komparatörün eşik geçiş anından çıkışın %50 noktasına kadar yorumlar: datasheet test koşulunda giriş eğimi verilmemiştir ve giriş eğiminden bağımsız tek anlamlı başlangıç noktası komparatörün tetiklendiği andır; girişin eğime bağlı kısmı @sec:esik'te hesaplanmıştır.

Çıkış, $t$ ($t_"rr"$ veya $t_"fr"$, %10–%90) sürede doğrusal geçer ve tam rampası $t\/0.8$'dir. FPGA eşiği $v$, %50 noktasından $(v - 0.5) t\/0.8$ sonra (yükselen kenar) veya önce (düşen kenar) yer alır. Çıkış rampası eşik anından önce başlayamayacağından %50 noktası en erken $0.5 t\/0.8$ anındadır:

$ G_r (t_P, t, v) = max(t_P, (0.5 t) / 0.8) + ((v - 0.5) t) / 0.8, quad quad G_f (t_P, t, v) = max(t_P, (0.5 t) / 0.8) + ((0.5 - v) t) / 0.8 $ <eq:g>

$G$, $t$'ye göre parçalı doğrusal ve dış bükeydir (@fig:gecikme). Bu nedenle maksimumu aralığın uçlarında, minimumu ise uçlarda veya kırılma noktasında ($t = 1.6 t_P$) bulunur; hesap motoru bu noktaları açıkça dener. $P_"min"$ için $D_r$ büyük ve $D_f$ küçük, $P_"max"$ için tersi seçilir (@tab:gecikme). Gecikmeler bit hızına bağlı değildir.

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

== Pulse ve Bit sürelerinin bileşimi

Önceki aşamalarda belirlenen sapmalar birleştirilerek FPGA'nın ölçeceği darbe süresi elde edilir:

$ P = T_(1\/2) + E_r + E_f + D_f - D_r $ <eq:pulse>

Bit süresi gecikmelerden etkilenmez, çünkü ardışık iki yükselen kenar aynı gecikmeyle kayar:

$ B = T_"bit" $ <eq:bit>

Null süresi decoder'da ayrıca sınırlanmaz (@sec:decoder); türetilmiş sınırları, bit ve pulse sınırlarının en kötü birleşiminden hesaplanır ve yalnız glitch sınırlarında ve tutarlılık denetimlerinde kullanılır:

$ N_"MIN" = max(0, B_"MIN" - P_"MAX"), quad N_"NOM" = B_"NOM" - P_"NOM", quad N_"MAX" = B_"MAX" - P_"MIN" $ <eq:null>

#figure(
  image("fig/f07_pulse_butcesi.svg", width: 100%),
  caption: [Pulse süresinin bileşenleri, @eq:pulse: (a)–(c) HS, (d)–(f) LS 12.5 kbps. Gri sütun $T_(1\/2)$, mavi sütunlar darbeyi uzatan, turuncu sütunlar kısaltan katkılardır.],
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

Burada $S$, sınır olan süredir ($P$, $B$ veya $N$). MIN sınırında $f_"lo"$ ve aşağı yuvarlama kullanılır, çünkü saat yavaşsa aynı süre daha az çevrimle sayılır ve aşağı yuvarlama kabul aralığını genişletir; MAX sınırında simetrik olarak $f_"hi"$ ve yukarı yuvarlama kullanılır. 50 MHz ve ±50 ppm için $f_"lo" = 49.9975$ MHz, $f_"hi" = 50.0025$ MHz'dir. Bu değerler uygulamada "Test toleransı eklenmiş süreler" görünümünde listelenir (@fig:s-sure).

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
  caption: [HS saat çevrimi sınırları. Üst dört satır decoder register'larıdır; Null satırları yalnız türetilmiş sınırlarda kullanılır.],
) <tab:clk>

#figure(
  shot("s03_config_rx_sureler"),
  caption: [Uygulamada test toleransı ve saat toleransı eklenmiş süreler ve saat çevrimi karşılıkları (@tab:clk ile aynı değerler).],
) <fig:s-sure>

LS 12.5 kbps için Min/Max Pulse 980/2915, Min/Max Bit 3704/4306 clk; türetilmiş Min/Max Null 1067/3222 clk'tir.

== Türetilen sınırlar <sec:turetilen>

Word gap eşiği ve glitch sınırları yukarıdaki değerlerden türetilir (@tab:turetilen). Glitch filtresi oranı (0.25) ve glitch hata oranları (0.10) tasarım tercihidir ve uygulamada değiştirilebilir (Glitch Filter ayarları).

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
  caption: [Türetilen sınırlar (clk, 50 MHz).],
) <tab:turetilen>

Word gap eşiğinin $4 C_"minB"$ seçilmesinin gerekçesi şudur: @eq:nullsinir'e göre word içindeki bir null en fazla $C_"maxB" - C_"minP"$ sürebilir (HS'te $539 - 81 = 458$ clk, yaklaşık 0.9 bit). Gerçek bir gap ise en az dört bittir; $4 C_"minB" = 1852$ clk eşiği bu iki durumu güvenle ayırır.

== Tutarlılık denetimleri <sec:kontroller>

Hesap motoru her çalıştırmada @tab:kontrol'deki koşulları denetler ve sonuçları Config sekmesinde listeler (@fig:s-config). Pulse tepesinde düz bölge koşulu, ARINC 429 Standart tanımında yükselen rampanın düşen rampa başlamadan tamamlanması koşuluna, yani $T_(1\/2,"MIN") > T_(r,"MAX")$'a indirgenir:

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
    [Glitch filtresi geçerli darbeyi bastırmaz], [$C_"GF" < C_"minP"$, $C_"GF" < C_"minN"$], [$20 < 81$, $20 < 94$ ✓],
    [Pulse ve bit sınırları ayrıktır], [Max Pulse < Min Bit], [$8.15 < 9.26$ µs ✓],
    [Alıcı FPGA'yı doğru seviyede sürer], [$"VOH" >= V_"IH"$, $"VOL" <= V_"IL"$], [$2.4 >= 2.0$, $0.4 <= 0.8$ ✓],
    botrule,
  ),
  caption: [RX tutarlılık koşulları. Varsayılan HS ve LS profillerinin tamamında koşullar sağlanır.],
) <tab:kontrol>

// ================================================================== 6 TX
= Verici zamanlama analizi <sec:tx>

== Saat çevrimi değerleri

Verici, bit ve pulse sürelerini nominal değerlerden yuvarlayarak üretir:

$ C_"bit" = max(2, "round"(T_("bit,NOM") f)), quad C_"pulse" = "round"(T_(1\/2,"NOM") f), quad C_"null" = C_"bit" - C_"pulse", quad C_"gap" = 4 C_"bit" $ <eq:txclk>

HS için Bit/Pulse/Null = 500/250/250 clk ve gap 2000 clk; LS 12.5 kbps için 4000/2000/2000 clk ve gap 16000 clk'tir. "Gecikme telafisi" seçeneği etkinse $C_"pulse"$ nominal $Delta_"drv" + Delta_"thr"$ kadar kısaltılır; "gap güvenlik payı" seçeneği etkinse $C_"gap" = ceil(4 T_"bit" f_"hi")$ olur.

== Hattaki darbe süresi

FPGA çıkışı $f_"lo"…f_"hi"$ aralığındaki bir saatle sayıldığından:

$ P_"FPGA" = (C_"pulse" / f_"hi", C_"pulse" / f, C_"pulse" / f_"lo") $ <eq:pfpga>

Hattaki darbe, FPGA darbesine iki kaymanın eklenmesiyle bulunur:

$ P_"line" = P_"FPGA" + Delta_"thr" + Delta_"drv" $ <eq:pline>

$Delta_"thr"$, FPGA çıkış kenarı ile driver giriş eşiği arasındaki kaymadır. HI-8597, TX1IN girişini $V_"IL" = 0.3 V_"DD"$ ile $V_"IH" = 0.7 V_"DD"$ arasında algılar @hi8597; FPGA çıkış kenarı LVCMOS33 için 3 ns (%10–%90) varsayılır:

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
    [ARINC $X$ sınırları], [4.75], [5.00], [5.25],
    botrule,
  ),
  caption: [HS hattaki ½ bit time (µs). LS 12.5 kbps için $X_"line"$ = 39.8465 / 40 / 40.1535 µs ve sınırlar 38–42 µs'dir.],
) <tab:tx>

#figure(
  image("fig/f09_tx_hat.svg", width: 100%),
  caption: [TX zinciri: FPGA TX1IN çıkışı ve HI-8597 hat çıkışı, MIN / NOM / MAX. Daireler HI-8597'nin %10 ölçüm noktalarını gösterir; $X_"line"$ rampa başlarından ölçülür.],
) <fig:tx>

== Eğim, düz bölgeler ve verici denetimleri

HI-8597'nin SLP girişi profile göre seçilir: $R > 14.5$ kbps ise SLP = 1 (1.5 µs), aksi halde SLP = 0 (10 µs) @hi8597. Darbe tepesindeki ve null fazındaki düz bölge rampa başlarından hesaplanır:

$ "Pulse düz bölgesi" = X_"line" - T_r = P_"line" - 0.9 T_r - 0.1 T_f, quad quad "Null düz bölgesi" = N_"line" - 0.9 T_f - 0.1 T_r $ <eq:txduz>

HS MIN köşesinde Pulse düz bölgesi $4.84825 - (0.9 dot 2.5 + 0.1 dot 2.5) = 2.348$ µs, LS MIN köşesinde 21.10 µs'dir; sinyal tam genliğe ulaşıp yeniden 0 V'a döner. Varsayılan HS profilinde bütün verici denetimleri sağlanır: FPGA VOH (2.4 V) ≥ driver VIH (2.31 V) ve FPGA VOL (0.4 V) ≤ driver VIL (0.99 V); gerçek bit hızı sapması %0.005; hattaki $Y$ (9.9995–10.0005 µs) ve $X_"line"$ (4.848–5.152 µs) ARINC sınırları içinde; gap 39.998 µs ≥ 4 · 9.75 µs; driver eğimleri ve $V_"DIFF"$ (9–11 V) ARINC sınırları içindedir.

// ================================================================== 7 SENARYO
= Test senaryoları <sec:senaryo>

== Senaryo oluşturma süreci

Bir test senaryosu, @fig:akis'teki altı adımda oluşturulur ve yürütülür. Bileşen profilleri ve test parametreleri seçilir; zamanlama analizi yürütülür ve tutarlılık denetimleri geçilir; register değerleri hesaplanır; değerler çekirdeğe yüklenir ve geri okunarak doğrulanır; senaryo seçilen ortamda yürütülür; ölçüm kayıtları değerlendirilir. Sonuçlar, bileşen, sınır veya test amacı değişikliğiyle senaryonun iyileştirilmesinde kullanılır.

== Senaryo parametrelerinin etkisi

@tab:senaryo, referans çalışma noktasından tek bir parametre değiştirildiğinde alıcı register değerlerinin nasıl değiştiğini gösterir. Değerler hesap motorundan doğrudan alınmıştır. Sistem saatinin iki katına çıkarılması bütün sınırları saat çevrimi cinsinden yaklaşık iki katına çıkarır; test toleransı sınırları simetrik olarak daraltır veya genişletir; ½ bit referansının değiştirilmesi yalnız Pulse sınırlarını etkiler. Hız profilinin değişmesi ise sınırları tümüyle yeniden belirler. Saat toleransının ±50 ppm'den ±200 ppm'e çıkarılması ve FPGA giriş standardının değiştirilmesi, 50 MHz'de bir saat çevriminden küçük etki yaptığından register değerlerini değiştirmemektedir.

#figure(
  table(
    columns: (1fr, auto, auto, auto, auto, auto, auto),
    align: (left, right, right, right, right, right, right),
    toprule,
    table.header([*Senaryo*], [*f (MHz)*], [*Min P*], [*Max P*], [*Min B*], [*Max B*], [*GF*]),
    midrule,
    ..D.scenarios.map(r => (
      r.name, str(r.clk), str(r.min_pulse), str(r.max_pulse), str(r.min_bit), str(r.max_bit), str(r.gf),
    )).flatten(),
    botrule,
  ),
  caption: [Senaryo parametrelerinin alıcı register değerlerine etkisi (clk). Bütün satırlarda tutarlılık denetimleri sağlanmaktadır.],
) <tab:senaryo>

== Örnek senaryo tanımları

@tab:ornek, platformla yürütülebilen tipik senaryoları yapılandırma, uyarım ve beklenen sonuç ile birlikte tanımlar. Sınır senaryolarında beklenen sonuçlar, decoder'ın sınır değerlerini tam değerinde kabul edip bir saat çevrimi dışında reddetmesine dayanır (@sec:decoder). Bu davranış RTL eş-simülasyonunda saat çevrimi doğruluğunda gözlenir; donanımda ise hat alıcı ve sürücü gecikmeleri nedeniyle Bit Diagnostic ile ölçülen süreler esas alınır.

#block(breakable: false)[
#figure(
  table(
    columns: (auto, 1fr, 1fr, 1fr),
    align: (left, left, left, left),
    toprule,
    table.header([*Senaryo*], [*Yapılandırma*], [*Uyarım*], [*Beklenen sonuç*]),
    midrule,
    [Kabul], [Analizden türetilen Custom sınırlar], [Nominal TX (250/250 clk), veri desenleri], [Bütün word'ler kabul; hata kaydı yok],
    [Pulse alt sınırı], [`min_pulse` = 81], [TX `PULSE_DUR` = 81 ve 80 clk], [81: kabul; 80: Pulse Glitch],
    [Pulse üst sınırı], [`max_pulse` = 408], [TX `PULSE_DUR` = 408 ve 409 clk], [408: kabul; 409: Pulse Stuck],
    [Bit alt sınırı], [`min_bit` = 463], [Pulse + Null = 463 ve 462 clk], [463: kabul; 462: Bit Early],
    [Gap ihlali], [Standart], [Word'ler arası 2 bit gap], [Gap Violation; standart gap'te alım sürer],
    [Parity], [Odd parity], [Even parity'li word], [Parity hatası; word reddedilir],
    [Hız uyuşmazlığı], [RX LS], [TX HS (veya tersi)], [Word kabul edilmez; Pulse Glitch / Pulse Stuck],
    [Hat polaritesi], [Standart], [Hat override HIGH / LOW / NULL], [Alıcı durumu `10` / `01` / `00`; A/B ters bağlantı tespiti],
    [Verici geri okuma], [TX BIT ve Word Checker etkin], [Sürekli gönderim], [Bütün word'ler eşleşir; `WORD_MISMATCH` yok],
    botrule,
  ),
  caption: [Örnek senaryo tanımları (HS, 50 MHz).],
) <tab:ornek>
]

== Geri döngü testleri

Geri döngü modunda kartın verici çıkışı, test edilecek alıcı girişlerine bağlanır; TX BIT kanalı verici hattını kart üzerindeki kendi alıcısıyla izler (@fig:s-loop). Test kümesi çekirdeğin bütün işlevlerini kapsar (@tab:loop). Başarısız denetimlerde uygulama olası nedeni yazar: kayıt biriminin kapalı olması, hattın sürekli geçersiz durumda kalması, A/B hattının ters bağlanması, bütün bitlerin ters alınması veya hatta sinyal bulunmaması. Sonuçlar test, denetim ve ölçüm düzeyinde listelenir ve metin ya da JSON raporu olarak kaydedilir.

#figure(
  table(
    columns: (auto, 1fr),
    align: (left, left),
    toprule,
    table.header([*Test*], [*Doğrulanan özellik*]),
    midrule,
    [Bağlantı ve kimlik, hazırlık], [Çekirdek kimliği, sürümü, yetenekleri, saat frekansı; reset, kayıt birimi ve checker hazırlığı],
    [Hat boşta seviyesi], [Boştayken bütün alıcıların NULL (`00`) görmesi; ters veya pull-up'lı alıcının tespiti],
    [Hat polaritesi], [Override HIGH / LOW / NULL ile alıcı durumları; A/B ters bağlantı, kopuk kablo, ters alıcı çıkışı],
    [Tek word (HS / LS)], [Word Builder ve parity; TX, TX BIT ve RX sayaçları, son word, checker],
    [Veri bütünlüğü (HS / LS)], [Desen word'lerinin sırası ve içeriğinin birebir alınması],
    [Bit zamanlaması (HS / LS)], [Bit Diagnostic ile ölçülen Pulse / Null / Bit sürelerinin kabul aralığında olması; sürücü + alıcı asimetrisi; hat gürültüsü],
    [Scheduler periyodu ve gap (HS / LS)], [Zaman damgası farklarının beklenen periyoda eşitliği; alıcının ölçtüğü gap],
    [Art arda gönderim (HS / LS)], [Minimum gap ile kesintisiz akışta kayıpsız ve hatasız alım],
    [HS ↔ LS geçişi], [Ardışık hız değişimlerinde alımın sürmesi],
    [Hız uyuşmazlığı tespiti], [Uyumsuz hızda word'ün reddedilmesi ve doğru hata türü],
    [Parity hatası tespiti], [Even parity'li word'ün reddedilmesi ve hata kaydı],
    [Gap ihlali tespiti], [2 bit gap'te Gap Violation; standart gap'e dönüşte alımın sürmesi],
    [Kayıt birimi denetimleri], [`ENABLE = 0`, `FREEZE` ve `GLOBAL_FREEZE` davranışı, `DROP_CNT`],
    [Custom yapılandırma], [Analizden türetilen TX/RX yapılandırması ile desen ve bit zamanlaması],
    botrule,
  ),
  caption: [Geri döngü test kümesi.],
) <tab:loop>

#figure(
  shot("s27_test_loopback"),
  caption: [Test sekmesi, geri döngü modu: kanal ve hız seçimi, test listesi ve sonuç tablosu.],
) <fig:s-loop>

== Bağımsız referans cihazla doğrulama <sec:ballard>

Geri döngü testi, verici ve alıcının aynı kart üzerinde ve aynı saatle çalışması nedeniyle bazı hataları gizleyebilir; örneğin vericinin ve alıcının aynı yönde hatalı olduğu bir durum geri döngüde fark edilmez. Bu nedenle uygulama, Ballard BusBox / OmniBusBox gibi bağımsız bir ARINC 429 referans cihazıyla doğrulama modunu da destekler (@fig:s-ballard). Bu modda verici yolu (kart → referans cihaz) ve alıcı yolu (referans cihaz → kart) birbirinden bağımsız olarak test edilir; böylece bir arızanın verici mi alıcı tarafında mı olduğu ayrılabilir.

- *Kart TX → referans RX:* tek word ve bit/label sırası, veri bütünlüğü deseni, Scheduler periyodunun referans cihazın zaman damgasıyla bağımsız olarak doğrulanması, minimum gap ile art arda gönderim, parity hatası üretimi ve HS ↔ LS geçişi.
- *Referans TX → kart RX:* tek word ve bit/label sırası, veri bütünlüğü deseni, alıcı zincirinin referans darbeye göre darbe süresi sapmasının ölçülmesi, art arda alım, parity hatası enjeksiyonu, hız uyuşmazlığı ve HS ↔ LS geçişi.
- *Çift yönlü yük testi:* her iki yönün eşzamanlı olarak doğrulanması.

#figure(
  shot("s28_test_ballard"),
  caption: [Test sekmesi, referans cihazla doğrulama modu.],
) <fig:s-ballard>

== Otonom periyodik test <sec:pcs>

Otonom modda seçilen test kümesi, çekirdeğin yanında bulunan bir komut sıralayıcının (AXIL Studio PCS) program belleğine bir kez yüklenir ve FPGA içinde periyodik olarak yürütülür (@fig:s-pcs). Bilgisayardan çekirdeğe test komutu gönderilmez; bilgisayar kapatılıp yeniden bağlandığında yalnız sıralayıcının veri belleğindeki sayaçlar okunur: toplam ve başarılı tur sayısı, test ve kanal bazında hata sayaçları, en yüksek hat gürültüsü ve ilk hatanın ayrıntıları (tur, test, kanal, neden, beklenen ve okunan değer). On beş testten oluşan küme; çekirdek kimliğini, hat boşta seviyesini ve polaritesini, HS ve LS tek word ve veri bütünlüğünü, minimum gap ile art arda gönderimi, hız geçişini, parity hatası, hız uyuşmazlığı ve gap ihlali tespitini, bit zamanlaması ile hat gürültüsünü ve kayıt birimi denetimlerini kapsar. Bu mod, dayanıklılık ve sistem entegrasyonu testlerinde arayüzün uzun süreler boyunca izlenmesini sağlar.

#figure(
  shot("s29_test_pcs"),
  caption: [Test sekmesi, otonom periyodik test modu: test kümesi, tur ayarları ve sayaç görünümü.],
) <fig:s-pcs>

== RTL eş-simülasyonu <sec:cosim>

Uygulama, çekirdeğin gerçek RTL modeline bağlanarak donanım olmadan da çalıştırılabilir. Bu modda RTL, GHDL ile sentezlenir ve Verilator veya Icarus Verilog ile simüle edilir; verici RTL içinde alıcıya ve TX BIT kanalına geri döngü olarak bağlıdır. Geri döngü test kümesi bu modda gerçek RTL'e karşı yürütülür ve uygulamanın test paketi aynı testleri, A/B ters bağlantı, ters alıcı çıkışı ve kopuk hat teşhisleri dahil, otomatik olarak doğrular. Bu sayede senaryolar donanım hazır olmadan geliştirilebilir ve sınır senaryoları saat çevrimi doğruluğunda gözlenebilir.

// ================================================================== 8 SONUÇLAR
= Sonuçlar ve TX–RX uyumu <sec:sonuc>

@tab:register, 50 MHz için hesaplanan alıcı register değerlerini üç profil için özetler. HS ve LS 12.5 kbps değerleri `a429_presets_pkg.vhd` ve `arinc429_ip.vhd` içindeki donanım ön ayarlarıyla aynıdır; tablo doğrudan hesap motorunun çıktısından üretilmiştir.

#let regrow(name, key) = (name, ..("HS", "LS", "LSW").map(p => [#D.at(p).rx_vars.at(key)]))
#figure(
  table(
    columns: (1fr, auto, auto, auto),
    align: (left, right, right, right),
    toprule,
    table.header([*Register / sınır (clk)*], [*HS*], [*LS 12.5k*], [*LS 12–14.5k*]),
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
  caption: [Alıcı register değerleri (50 MHz, ±50 ppm, $epsilon = 0.05$, HI-8591, LVCMOS33).],
) <tab:register>

Vericinin ürettiği nominal değerler (HS: Pulse 250, Bit 500 clk) alıcı sınırları içindedir: $81 <= 250 <= 408$ ve $463 <= 500 <= 539$. @eq:nullsinir'e göre 250 clk'lik bir pulse için kabul edilen null aralığı $463 - 250 = 213$ ile $539 - 250 = 289$ clk arasıdır ve vericinin ürettiği 250 clk'lik null bu aralıktadır (@fig:pn'deki üçgen işaret). Bu nedenle geri döngü testi en kötü köşelerde de sınırların dışına çıkmaz.

// ================================================================== 9 DOĞRULAMA
= Doğrulama <sec:dogrulama>

Platformun ve raporun doğruluğu dört bağımsız yoldan sağlanmıştır:

+ *Hesap motoru ile tutarlılık.* Şekiller, sayısal tablolar ve @tab:register, `tools/elec_doc/gen_figures.py` tarafından uygulamanın hesap motorundan; ekran görüntüleri `tools/elec_doc/screenshots.py` tarafından uygulamanın kendisinden üretilir.
+ *Elle yeniden hesaplama.* @tab:esik-hs, @tab:gecikme, @tab:pulse, @tab:clk ve @tab:tx'teki ara adımlar elle hesaplanmış ve hesap motoru çıktısıyla karşılaştırılmıştır.
+ *Donanım ile tutarlılık.* 50 MHz ön ayarları `a429/presets.py` ile yeniden hesaplanmış ve VHDL sabitleriyle birebir aynı bulunmuştur.
+ *Test paketleri.* Çekirdek 20 VHDL testbench'i, AXI4-Lite arayüz testbench'i, netlist düzeyinde geri döngü testi ve 13 biçimsel ispatla; uygulama, RTL eş-simülasyonu testleri dahil 53 otomatik testle doğrulanmıştır.

// ================================================================== 10 SINIRLAR
= Platformun sınırları <sec:sinirlar>

*Baskın etki.* HS'te $|E_r| + |E_f|$ 3 µs'yi aşarken alıcı gecikmesi yaklaşık 1 µs'dir. $P_"min"$'in küçük çıkmasının (1.72 µs) nedeni, en zayıf geçerli genliğin (6.5 V), en yüksek eşiğin (6.5 V) ve en yavaş eğimin (2 µs) aynı anda seçilmesidir; bu birleşim fiziksel olarak mümkün olduğundan sınırlar bu köşeyi kapsamak zorundadır.

*Kablo ve kenar biçimi.* Kablo etkisi ayrıca modellenmez (V3) ve kenarlar doğrusal kabul edilir (V1).

*Verici köşe eşleşmesi.* $X_"line"$ hesabında $T_r$ ve $T_f$'nin aynı köşeden geldiği varsayılır. Yükselen ve düşen eğimlerin bağımsız uçlarda olabileceği bir driver için $X_"line"$ aralığı $±0.1 |T_(r,"MAX") - T_(f,"MIN")|$ kadar genişler; HI-8597 HS profilinde bu durumda en kısa $X_"line"$ 4.72 µs olur ve 4.75 µs alt sınırının altına düşer.

*Referans cihaz ölçüm çözünürlüğü.* Referans cihazın zaman damgası 1 µs çözünürlüktedir; bu nedenle referans cihazla yapılan periyot doğrulaması, saat frekansı ayarındaki hatalar gibi kaba sapmaları yakalar, ancak ppm mertebesindeki saat kaymasını ölçemez.

*Doğrulanmamış profiller.* HI-8585, HI-8592 ve HS-3182 sürücü profilleri bu çalışmada datasheet'lerle doğrulanmamıştır.

// ================================================================== 11 DEĞERLENDİRME
= Genel değerlendirme <sec:degerlendirme>

Bu raporda, ARINC 429 arayüzlerinin doğrulanması için FPGA tabanlı bir test IP çekirdeği ile bu çekirdeği yapılandıran ve yürüten #app uygulamasından oluşan bir test platformu sunulmuştur. Standardın hat üzerinde tanımladığı zaman sınırları ile FPGA'nın gözlediği süreler arasındaki farkın, kullanılan bileşenlere bağlı ve ihmal edilemeyecek büyüklükte olduğu gösterilmiş; bu farkı en kötü durum koşullarında sınırlayan uçtan uca zamanlama sapması analizi kaynaklarıyla birlikte verilmiştir. Analizin sonuçları register değerlerine kadar izlenebilir biçimde türetilmiş ve donanım ön ayarlarıyla birebir doğrulanmıştır.

Test IP çekirdeği bu sınırları çalışma sırasında uygulamakta, Null süresini Bit penceresi üzerinden ARINC 429 tanımıyla tutarlı biçimde denetlemekte, hataları sınıflandırmakta ve her bitin süresini ölçmektedir. #app ise bileşen profillerinden senaryoyu oluşturmakta, çekirdeğe yüklemekte, geri döngü, bağımsız referans cihaz, otonom periyodik test ve RTL eş-simülasyonu ortamlarında yürütmekte ve sonuçlardan teşhis bilgisi üretmektedir. Böylece bileşen veya test amacı değişikliği, elle hesap yerine yalnızca profil ve senaryo güncellemesi gerektiren, gerekçesi belgelenmiş ve tekrarlanabilir bir sürece dönüşmektedir.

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
    [$Y$ ± %2.5, $X$ ± %5, rise/fall 1.5 ± 0.5 ve 10 ± 5 µs], [Kaynakla doğrulandı @aim-tutorial],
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

#let rows-table(p, key, cap) = {
  let d = D.at(p)
  figure(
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
  )
}

#for (p, nm) in (("HS", "HS (100 kbps)"), ("LS", "LS (12.5 kbps)"), ("LSW", "LS (12–14.5 kbps)")) {
  rows-table(p, "rx_rows", [RX ara değerleri, #nm.])
  let d = D.at(p)
  figure(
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
  )
  rows-table(p, "tx_rows", [TX değerleri, #nm. Saat çevrimleri: Pulse #d.tx_clk.pulse, Null #d.tx_clk.null, Bit #d.tx_clk.bit, Gap #d.tx_clk.gap clk.])
}

= Revizyon geçmişi ve yeniden üretim <ek:rev>

#figure(
  table(
    columns: (auto, auto, 1fr),
    align: (left, left, left),
    toprule,
    table.header([*Rev.*], [*Commit*], [*Değişiklik*]),
    midrule,
    [1], [`899397c`], [İlk sürüm: elektriksel hesap dokümanı. TX tek bit dalga formu HI-8597 Figure 2'ye göre %10 noktalarıyla hesaplandı.],
    [2], [`c917cfe`], [RX $X$ referansı hatalı olarak geçişlerin %10 noktalarına alındı ($c_r = 0.1$, $c_f = 0.9$).],
    [3], [`430e282`], [@aim-tutorial s. 12 şekli vektör koordinatlarıyla yeniden incelendi; $X$ ve $Y$ rampa başlarından ölçülecek biçimde düzeltildi ("ARINC 429 Standart"). TX'e $X_"line"$ eklendi; 50 MHz ön ayarları yeniden hesaplandı.],
    [4], [`9f524e9`], [Rapor Typst ile yeniden dizildi; şekiller vektör olarak üretildi. Decoder'ın Null'ı Bit penceresi üzerinden sınırladığı açıklandı.],
    [5], [—], [Rapor, test platformunun tamamını (Test IP çekirdeği, #app, test senaryoları) kapsayacak biçimde genişletildi; özet ve giriş yeniden yazıldı; uygulama ekran görüntüleri, IP mimari şeması ve senaryo akışı eklendi.],
    botrule,
  ),
  caption: [Revizyon geçmişi.],
) <tab:rev>

Rapor, şekiller, sayısal veri ve ekran görüntüleri şu komutla yeniden üretilir (Typst derleyicisi `pip install -r tools/elec_doc/requirements.txt` ile kurulur; ekran görüntüleri için PySide6 gerekir):

```
py tools/elec_doc/build_doc.py --shots
```

Formül değişikliği saat çevrimi değerlerini de değiştiriyorsa ayrıca `vhdl/scripts/gen_axil_spec.py` ile `arinc429_ip.vhd` ön ayarları ve `a429_presets_pkg.vhd` 50 MHz sabitleri güncellenmeli, Python, simülasyon ve biçimsel testler yeniden çalıştırılmalıdır.
