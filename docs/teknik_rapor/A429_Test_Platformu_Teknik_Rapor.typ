// ARINC-429 FPGA IP çekirdeği ve analiz uygulaması teknik raporu — Typst kaynağı
// Derleme: py tools/elec_doc/build_doc.py [--shots]   (şekiller + veri + ekran görüntüleri + PDF)

#let D = json("data/sonuclar.json")
#let app-full = [A429 Konfigürasyon, Test ve Analiz Uygulaması]   // ilk geçtiği yerde
#let app = [uygulama]                                            // sonraki geçişlerde
#let title-short = [ARINC-429 FPGA IP Çekirdeği ve Analiz Uygulaması]
#let rev = "Rev. 6"
#let rev-date = "30 Kasım 2026"

#set document(
  title: "ARINC-429 Arayüzlerinin Test ve Doğrulaması için Yapılandırılabilir FPGA IP Çekirdeği ve Analiz Uygulaması Geliştirilmesi",
  keywords: ("ARINC-429", "FPGA IP çekirdeği", "test ve doğrulama", "hata yeri tespiti", "bit diyagnostik"),
)
#let body-header = {
  set text(8.5pt, fill: luma(90))
  title-short
  h(1fr)
  [Teknik Rapor · #rev]
  v(-6pt)
  line(length: 100%, stroke: 0.4pt + luma(150))
}
#let page-footer = context {
  set text(8.5pt, fill: luma(90))
  align(center, counter(page).display())
}
#set page(paper: "a4", margin: (x: 2.3cm, top: 2.6cm, bottom: 2.4cm), numbering: none, header: none, footer: none)
#set text(font: "New Computer Modern", size: 10.5pt, lang: "tr")
#set par(justify: true, leading: 0.62em, first-line-indent: 0em, spacing: 0.95em)
#set heading(numbering: "1.1.1")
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
#let shot(file, w: 100%) = box(stroke: 0.5pt + luma(170), inset: 0pt, image("shots/" + file + ".png", width: w))

// ------------------------------------------------------------------ başlık bloğu
// Kapak sayfası
#v(4.2cm)
#align(center)[
  #text(9pt, tracking: 2pt, fill: luma(90))[TEKNİK RAPOR]
  #v(0.9cm)
  #line(length: 70%, stroke: 0.6pt + luma(120))
  #v(0.6cm)
  #text(17pt, weight: "bold")[ARINC-429 Arayüzlerinin Test ve Doğrulaması için \ Yapılandırılabilir FPGA IP Çekirdeği ve \ Analiz Uygulaması Geliştirilmesi]
  #v(0.6cm)
  #line(length: 70%, stroke: 0.6pt + luma(120))
  #v(1.2cm)
  #text(11pt)[FPGA IP Çekirdeği · #app-full]
  #v(4.5cm)
  #text(10.5pt)[#rev \ #rev-date]
]

// Ön kısım: romen rakamlı sayfa numaraları
#pagebreak()
#set page(numbering: "i", footer: page-footer)
#counter(page).update(1)

#heading(numbering: none, outlined: true)[Özet]
#block(width: 100%)[
  #set par(justify: true)
  ARINC-429, havacılık sistemlerinde ekipmanlar arasında sayısal veri aktarımı için yaygın olarak kullanılan bir haberleşme standardıdır. Bu arayüzlerin test ve doğrulamasında iki konu birlikte ele alınmalıdır: standarda uymayan hatalı sinyallerin güvenilir biçimde tespit edilmesi ve tespit edilen hatanın kaynağının belirlenmesi. Bir hata; sinyali üreten hat sürücü entegresinden, sinyali alan hat alıcı entegresinden, FPGA tasarımından veya kablolamadan kaynaklanabilir.

  FPGA, ARINC-429 hattındaki sinyali doğrudan gözlemleyemez; sinyali hat alıcı entegresinin çıkışı üzerinden okur. Bu nedenle FPGA'da ölçülen bit süreleri, kullanılan entegrelerin özelliklerine bağlı olarak standartta tanımlanan değerlerden farklılaşır. Sınırları yalnızca standarttaki değerlere göre belirlenen bir test düzeneği, uygun sinyalleri reddedebilir veya hatalı sinyalleri kabul edebilir. Ayrıca yalnızca geçti/kaldı sonucu veren bir test, hatanın hangi kanalda, hangi veri bitinde ve ne zaman oluştuğunu göstermez.

  Bu çalışmada, ARINC-429 arayüzlerinin test ve doğrulaması için yapılandırılabilir bir FPGA IP çekirdeği ve #app-full geliştirilmiştir. IP çekirdeği; çok kanallı alıcı (RX), verici (TX) ve verici geri okuma (TX BIT) kanallarından oluşur. Algılanan hatalar, sekiz fiziksel ve üç doğrulama hata bayrağı ile türüne ve oluştuğu bite göre sınıflandırılır. Her veri paketi ve hata kaydı, 64 bit zaman damgasıyla saat çevrimi çözünürlüğünde (50 MHz'de 20 ns) saklanır. Bit diyagnostik birimi, alınan her veri paketinin bitlerine ait HIGH/LOW (½ bit süresi), NULL ve anlık bozulma sürelerini tek tek ölçer.

  IP çekirdeği, alınan ve gönderilen veri paketlerini ve oluşan hataları sayaçlarla tutar; bu sayaçlar sayesinde arayüz uzun süre boyunca izlenebilir. Verici geri okuma kanalı, gönderilen her veri paketini hattan geri okuyarak gönderilen değerle karşılaştırır. Alıcının bir biti geçerli sayması için gereken minimum ve maksimum süreler ile anlık bozulma toleransları, FPGA yeniden programlanmadan, çalışma sırasında yazmaçlar üzerinden değiştirilebilir. Verici kanalı ise bit sürelerini, Parity türünü ve hat seviyesini değiştirerek bilerek hatalı sinyal üretebilir. Böylece alıcının hataları doğru tespit edip etmediği sınanır.

  Uygulama, IP çekirdeğini yapılandırır, test senaryolarını yürütür ve sonuçları analiz eder. Ayrıca ARINC hız profili, hat alıcı, hat sürücü ve FPGA giriş/çıkış standardı bilgilerinden entegreye özgü kabul sınırlarını hesaplar ve bunları yazmaç değerlerine dönüştürür. Uygulama, IP çekirdeğinden okunan kayıtları beş farklı görünümde sunar. Veri paketi listesinde her paketin alanlarını (Label, SDI, Data, SSM ve Parity biti), zaman damgasını ve bir önceki paket ile arasındaki süreyi gösterir. Dalga formu görünümünde seçilen veri paketini ölçülen bit süreleriyle çizer. Bit diyagnostik görünümünde her bitin ölçülen sürelerini, hata listesinde ise her hatanın türünü, oluştuğu biti ve zamanını listeler. İstatistik görünümünde hata oranını, toplam veri paketi ve hata sayılarını verir. Uygulama tüm değerleri hesapladığı kabul sınırlarıyla karşılaştırarak geçti veya kaldı olarak işaretler. Başarısız kontrollerde olası arıza nedenini de raporlar.

  Test senaryoları üç farklı ortamda çalıştırılabilir. Geri döngü testinde kartın verici çıkışı kendi alıcı girişlerine bağlanır ve IP çekirdeğinin tüm işlevleri tek kart üzerinde doğrulanır. Bağımsız referans cihazla yapılan testlerde verici ve alıcı yolları ayrı ayrı test edilir; böylece hatanın verici tarafında mı, alıcı tarafında mı olduğu ayrıştırılır. Otonom periyodik testte seçilen testler FPGA içindeki komut sıralayıcıya yüklenir ve bilgisayar bağlı olmadan sürekli çalışır. Bilgisayar sonradan bağlandığında tamamlanan tur sayısı, hata sayaçları ve ilk hatanın ayrıntıları okunur.

  Geliştirilen platform sayesinde standarda uygun sinyallerin hatalı olarak reddedilmesi ve hatalı sinyallerin gözden kaçması önlenir. Hatanın yeri kanal ve bit düzeyinde belirlenebilir. Entegre değişikliği yalnızca ilgili profilin güncellenmesini gerektirir. Zaman damgalı kayıtlar sayesinde test sonuçları izlenebilir ve tekrarlanabilir hale gelir.

  #v(0.3em)
  *Anahtar kelimeler:* ARINC-429, FPGA IP çekirdeği, test ve doğrulama, hata yeri tespiti, bit diyagnostik, zamanlama analizi, hata enjeksiyonu, senaryo tabanlı test.
]

#pagebreak()
#[
  #set text(10pt)
  #set par(leading: 0.55em, spacing: 0.7em)
  #outline(title: [İçindekiler], indent: 1.2em, depth: 2)
]

// ================================================================== SEMBOLLER VE TERİMLER
#pagebreak()
#heading(numbering: none)[Semboller ve terimler]

Raporda İngilizce terimler teknik literatürdeki yaygın Türkçe karşılıklarıyla yazılmıştır; karşılıklar @tab:terim'de verilmiştir. Kısaltmalar (FPGA, RX, TX, TX BIT), ARINC-429 alan adları (Label, SDI, Data, SSM, Parity), hat seviyeleri (HIGH, NULL, LOW), hata bayrağı adları ve yazmaç adları özgün biçimleriyle kullanılmıştır.

#figure(
  table(
    columns: (auto, auto),
    align: (left, left),
    toprule,
    table.header([*Türkçe terim*], [*İngilizce karşılığı*]),
    midrule,
    [veri paketi], [word],
    [bit süresi], [bit time],
    [½ bit süresi], [½ bit time],
    [boşluk (paketler arası)], [gap],
    [anlık bozulma], [glitch],
    [bit diyagnostik], [bit diagnostic],
    [çözücü], [decoder],
    [hata yeri tespiti], [fault localization],
    [hat alıcı], [line receiver],
    [hat sürücü], [line driver],
    [IP çekirdeği], [IP core],
    [yazmaç], [register],
    [kayıt birimi], [logger],
    [geri döngü], [loopback],
    [hata enjeksiyonu], [fault injection],
    [zaman damgası], [timestamp],
    botrule,
  ),
  caption: [Terimler ve İngilizce karşılıkları.],
) <tab:terim>

#show figure.where(kind: table): set block(breakable: true)
#figure(
  table(
    columns: (auto, 1fr, auto),
    align: (left, left, center),
    toprule,
    table.header([*Sembol*], [*Tanım*], [*Birim*]),
    midrule,
    table.cell(colspan: 3)[_ARINC-429 profili_],
    $R_"MIN", R_"NOM", R_"MAX"$, [Profilin en düşük, nominal ve en yüksek bit hızı], [kbps],
    $Y = T_"bit"$, [Bit süresi: yükselen rampa başından sonraki bitin rampa başına], [µs],
    $X = T_(1\/2)$, [½ bit süresi: yükselen rampa başından düşen rampa başına (HIGH/LOW kısmı)], [µs],
    $delta_"bit", delta_(1\/2)$, [$Y$ ve $X$ bağıl toleransları (0.025; 0.05)], [—],
    $t_r, t_f$, [Yükselme / düşme süresi, %10–%90 aralığı], [µs],
    $T_r, T_f$, [Tam rampa süresi (%0–%100), $T = t\/k$], [µs],
    $k$, [%10–%90 aralığının tam rampaya oranı (0.8)], [—],
    $A$, [Hat alıcı girişindeki diferansiyel genlik], [V],
    table.cell(colspan: 3)[_Hat alıcı (HI-8591) ve FPGA_],
    $V_1, V_N$, [Veri (ONE/ZERO) ve NULL karar eşikleri], [V],
    $c_r, c_f$, [$X$ başlangıç ve bitiş noktalarının rampa üzerindeki konumu], [—],
    $E_r, E_f$, [Yükselen / düşen kenar eşik sapması], [µs],
    $t_"PLH", t_"PHL"$, [Hat alıcı yayılım gecikmeleri], [ns],
    $t_"rr", t_"fr"$, [Hat alıcı çıkışının %10–%90 geçiş süreleri], [ns],
    $v$, [FPGA giriş eşiğinin hat alıcı çıkış salınımına oranı], [—],
    $G_r, G_f$, [Eşik anından FPGA algılamasına kenar gecikmesi fonksiyonu], [ns],
    $D_r, D_f$, [Seçilen köşedeki kenar gecikmeleri], [µs],
    $P$, [FPGA'da ölçülen HIGH/LOW süresi], [µs],
    $N$, [FPGA'da ölçülen NULL süresi], [µs],
    $B$, [FPGA'da ölçülen bit süresi], [µs],
    table.cell(colspan: 3)[_Saat ve sayaç_],
    $f, f_"lo", f_"hi"$, [Sistem saati ve ±ppm toleranslı uçları], [MHz],
    $epsilon$, [Test toleransı (güvenlik payı)], [—],
    $C$, [Saat çevrimi cinsinden sınır değeri], [clk],
    table.cell(colspan: 3)[_Hat sürücü (HI-8597)_],
    $P_"FPGA"$, [FPGA'nın ürettiği HIGH/LOW süresi], [µs],
    $Delta_"thr", Delta_"drv"$, [FPGA → hat sürücü eşik kayması, hat sürücü gecikme asimetrisi], [µs],
    $P_"line"$, [Hattaki HIGH/LOW süresi, %10 → %10 noktaları arası (HI-8597 tanımı)], [µs],
    $X_"line"$, [Hattaki ½ bit süresi, ARINC-429 standart tanımı], [µs],
    botrule,
  ),
  caption: [Raporda kullanılan semboller. MIN / NOM / MAX sırasıyla en küçük, nominal ve en büyük değeri gösterir.],
  kind: table,
) <tab:semboller>
#show figure.where(kind: table): set block(breakable: false)

// ================================================================== 1 GİRİŞ (gövde: arap rakamlı sayfa numaraları)
#pagebreak()
#set page(numbering: "1", header: body-header, footer: page-footer)
#counter(page).update(1)
= Giriş <sec:giris>

== Arka plan

ARINC-429, sivil ve askerî havacılık sistemlerinde ekipmanlar arasında sayısal veri aktarımı için yaygın olarak kullanılan bir haberleşme standardıdır @arinc429. Veri, ±10 V genlikli, eğimli kenarlara sahip ve üç seviyeli (HIGH, NULL, LOW) bir dalga formu ile iletilir. Standart bu dalga formunun zaman parametrelerini toleranslarıyla birlikte tanımlar: yüksek hızda ½ bit süresi 5 µs ± %5, bit süresi 10 µs ± %2.5'tir @aim-tutorial.

Bir ARINC-429 arayüzünün test ve doğrulamasında iki konu birlikte ele alınmalıdır: standarda uymayan hatalı sinyallerin güvenilir biçimde tespit edilmesi ve tespit edilen hatanın kaynağının belirlenmesi. Bir hata; sinyali üreten hat sürücü entegresinden, sinyali alan hat alıcı entegresinden, FPGA tasarımından veya kablolamadan kaynaklanabilir.

Bu raporda, bu iki ihtiyacı birlikte karşılamak için geliştirilen yapılandırılabilir bir FPGA IP çekirdeği ve #app-full sunulmaktadır. IP çekirdeği FPGA üzerinde çalışır; ARINC-429 hattından veri alır, hatta veri gönderir, hataları sınıflandırır ve her bitin süresini ölçer. Uygulama ise IP çekirdeğini yapılandırır, test senaryolarını yürütür ve sonuçları analiz eder.

== Problem tanımı

=== FPGA hattı doğrudan gözlemleyemez

ARINC-429'un zaman sınırları hat üzerinde tanımlıdır. FPGA ise hattaki analog sinyali değil, hat alıcı entegresinin ürettiği lojik sinyali okur. Bu iki sinyal arasındaki fark dört etkiden kaynaklanır:

- eğimli kenarlar ile hat alıcının karar eşiklerinin kesişim anları,
- hat alıcı entegrenin yayılım gecikmeleri,
- FPGA giriş eşiğinin hat alıcı çıkış geçişi üzerindeki konumu,
- FPGA saatinin çözünürlüğü ve toleransı.

Bu etkilerin toplamı küçük değildir. Yüksek hızda 4.75–5.25 µs olan ½ bit süresi aralığı, FPGA girişinde 1.72–7.76 µs aralığına genişleyebilir; düşük hızda 38–42 µs olan aralık 20.6–55.5 µs olur (@sec:zaman). Sınırları yalnızca standarttaki değerlere göre belirlenen bir test düzeneği uygun sinyalleri reddedebilir; sınırları deneme yanılmayla genişletilmiş bir düzenek ise hatalı sinyalleri kabul edebilir.

=== Kabul sınırları entegreye bağlıdır

Doğru kabul sınırları; hat alıcı entegrenin eşik gerilimlerine, yayılım gecikmelerine ve çıkış geçiş sürelerine, FPGA'nın giriş standardına, sistem saatine ve verici tarafında hat sürücünün kenar eğimleri ile gecikmelerine bağlıdır. Bu bileşenlerden biri değiştiğinde sınırların yeniden hesaplanması gerekir. Hesap çok sayıda en kötü durum koşulu, yuvarlama yönü ve ölçüm noktası yorumu içerdiğinden elle yapıldığında hataya açıktır.

=== Geçti/kaldı sonucu yetersizdir

Yalnızca geçti veya kaldı sonucu veren bir test, hatanın hangi kanalda, hangi veri bitinde ve ne zaman oluştuğunu göstermez. Bu bilgi olmadan hatanın hat sürücüden mi, hat alıcıdan mı, FPGA tasarımından mı yoksa kablolamadan mı kaynaklandığı belirlenemez.

=== Farklı test amaçları farklı ayar gerektirir

Kabul testi standarda uygun her sinyalin kabul edildiğini, sınır testi alıcının sınırın hemen içinde ve dışında doğru karar verdiğini, hata enjeksiyonu testi ise Parity hatası, boşluk ihlali ve hız uyuşmazlığı gibi durumların doğru sınıflandırıldığını göstermelidir. Uzun süreli testlerde ise arayüzün bilgisayara bağlı kalmadan izlenmesi gerekir.

== Önerilen yaklaşım

Çalışmada geliştirilen platform, üç bileşenin birlikte çalışmasına dayanır (@fig:akis):

- Zamanlama analizi. Hat alıcının kabul etmesi gereken en kısa ve en uzun süreler, sinyal zincirindeki her elemanın kenar zamanlamasında yol açtığı sapma ayrı ayrı modellenerek ve bu sapmalar en kötü durum koşullarında birleştirilerek hesaplanır (@sec:zaman).
- FPGA IP çekirdeği. Hesaplanan sınırları çalışma sırasında uygular; hataları türüne ve oluştuğu bite göre kaydeder, her bitin sürelerini ölçer ve bilerek hatalı sinyal üretebilir (@sec:ip).
- Uygulama. Bileşen profillerinden sınırları hesaplar, IP çekirdeğine yükler, test senaryolarını üç farklı ortamda yürütür, kayıtları analiz eder ve hatanın olası kaynağını raporlar (@sec:app, @sec:senaryo).

#figure(
  image("fig/f11_senaryo_akisi.svg", width: 100%),
  caption: [Test senaryosunun oluşturulması ve yürütülmesi: bileşen profillerinden sonuca, sonuçtan senaryonun iyileştirilmesine.],
) <fig:akis>

== Çözülen problemler

#figure(
  table(
    columns: (auto, 1fr),
    align: (left, left),
    toprule,
    table.header([*Problem*], [*Platformdaki karşılığı*]),
    midrule,
    [Uygun sinyalin reddedilmesi veya hatalı sinyalin kabulü], [Kabul sınırları, kullanılan entegrelerin oluşturabileceği bütün sürelerin en kötü durum zarfından hesaplanır (@sec:zaman)],
    [Entegre değişikliğinde yeniden hesap ihtiyacı], [Değişiklik yalnızca ilgili profilin güncellenmesini gerektirir; yazmaç değerleri otomatik olarak yeniden hesaplanır (@sec:app-config)],
    [Hatanın yerinin belirlenememesi], [Hata bayrakları, bit numarası, zaman damgası, bit diyagnostik ölçümleri ve referans cihazla ayrı ayrı yapılan verici/alıcı testleri (@sec:hatayeri)],
    [Test ayarlarının gerekçelendirilememesi], [Her yazmaç değeri, kaynağı belirtilmiş formüllere ve datasheet değerlerine kadar izlenebilir; formüller uygulamada gösterilir (@fig:s-formul)],
    [Farklı test amaçları], [Kabul, sınır, hata enjeksiyonu ve periyodik sağlık testleri aynı platformda yürütülür (@sec:senaryo)],
    [Uzun süreli izleme], [Sayaçlar ve FPGA içinde bilgisayardan bağımsız çalışan otonom periyodik test (@sec:pcs)],
    botrule,
  ),
  caption: [Platformun ele aldığı problemler ve karşılıkları.],
) <tab:cozum>

== Katkılar

+ ARINC-429 ölçüm tanımlarının birincil kaynak üzerinden doğrulanması ve hat alıcı/hat sürücü zinciri için kaynaklara dayalı bir zamanlama sapması modelinin oluşturulması.
+ Bu modeli entegreye özgü yazmaç değerlerine dönüştüren, izlenebilir ve otomatik bir hesaplama yönteminin geliştirilmesi.
+ Hesaplanan sınırları çalışma sırasında uygulayan, hataları sınıflandıran, her bitin süresini ölçen ve hata enjeksiyonu yapabilen, üreticiden bağımsız bir FPGA IP çekirdeğinin tasarlanması.
+ IP çekirdeğini yapılandıran, test senaryolarını üç ortamda yürüten ve kayıtlardan hatanın yerini ve olası nedenini çıkaran bir uygulamanın geliştirilmesi.

== Raporun düzeni

@sec:arinc ARINC-429 fiziksel katmanının zaman tanımlarını ve ölçüm noktalarını, @sec:ip FPGA IP çekirdeğinin yapısını, @sec:app uygulamayı ekran görüntüleriyle anlatır. @sec:zaman alıcı ve verici zamanlama sınırlarının hesabını adım adım verir. @sec:senaryo test senaryolarını ve hata yeri tespitini, @sec:sonuc sonuçları, doğrulamayı ve sınırları, @sec:degerlendirme genel değerlendirmeyi içerir.

Aksi belirtilmedikçe sayısal örnekler şu çalışma noktası içindir: *yüksek hız (100 kbps), $f = 50$ MHz, ±50 ppm, $epsilon = 0.05$, hat alıcı HI-8591, FPGA girişi LVCMOS33, hat sürücü HI-8597.*

// ================================================================== 2 ARINC
= ARINC-429 fiziksel katman tanımları ve ölçüm noktaları <sec:arinc>

== Bit hızı, seviyeler ve kodlama

ARINC-429 iki bit hızı tanımlar ve aynı hatta ikisinin birlikte kullanılmasına izin vermez @aim-tutorial. Veri, HIGH / NULL / LOW üç seviyeli bipolar RZ (Return-to-Zero) biçiminde kodlanır @arinc429: "1" biti ilk yarı süresinde HIGH, "0" biti LOW seviyesindedir ve her bit ikinci yarıda NULL seviyesine döner (@fig:rz). Her bitin NULL ile bitmesi, ayrı bir saat hattı olmadan bit sınırlarının belirlenmesini sağlar. Veri paketleri arasında en az dört bit süresi NULL bulunur @aim-api. Standardın aslı @arinc429 ücretli ve telif korumalı olduğundan bu çalışmada değerler, standardı özetleyen @aim-tutorial ve @aim-api'den alınmıştır.

#figure(
  table(
    columns: (auto, 1fr, auto),
    align: (left, left, left),
    toprule,
    table.header([*Parametre*], [*Değer*], [*Kaynak*]),
    midrule,
    [Düşük hız (LS)], [12.5 kbps; izinli aralık 12–14.5 kbps], [@aim-api, @aim-tutorial s. 11],
    [Yüksek hız (HS)], [100 kbps ± %1], [@aim-api, @aim-tutorial s. 11],
    [Verici çıkışı], [HIGH +10 V ± 1 V · NULL 0 V ± 0.5 V · LOW −10 V ± 1 V], [@aim-tutorial s. 11],
    [Alıcı girişi], [HIGH +6.5…13 V · NULL +2.5…−2.5 V · LOW −6.5…−13 V], [@aim-tutorial s. 11],
    [Paketler arası boşluk], [En az 4 bit süresi NULL], [@aim-api s. 3],
    [Veri paketi], [32 bit: Label, SDI, Data, SSM, Parity], [@aim-tutorial s. 13],
    [Bit sırası], [Label en anlamlı bit önce; kalan 24 bit en az anlamlı bit önce], [@aim-api s. 4],
    [Hat], [78 Ω blendajlı bükümlü çift; verici çıkış empedansı 75 Ω ± 5 Ω; alıcı girişi ≥ 8 kΩ; en çok 20 alıcı], [@aim-tutorial s. 10],
    botrule,
  ),
  caption: [ARINC-429 fiziksel katmanının temel parametreleri.],
) <tab:arinc-temel>

#figure(
  image("fig/f02_bipolar_rz.svg", width: 100%),
  caption: [Bipolar RZ kodlama: "10110" bit dizisi ve ardından gelen paketler arası boşluk (HS, nominal, HI-8597 eğimi 1.5 µs). $X$ ve $Y$ her bitin yükselen rampa başından ölçülür.],
) <fig:rz>

== Dalga formu zaman parametreleri

Dalga formunun zaman parametreleri ve toleransları @aim-tutorial'in "Waveform Parameters" bölümünde (s. 12) tanımlanmıştır (@tab:dalga). HI-8597 hat sürücünün eğim aralıkları (HS 1.0/1.5/2.0 µs, LS 5/10/15 µs) bu sınırlarla örtüşür @hi8597.

#figure(
  table(
    columns: (auto, auto, 1fr, 1fr),
    align: (left, center, left, left),
    toprule,
    table.header([*Parametre*], [*Sembol*], [*Yüksek hız*], [*Düşük hız*]),
    midrule,
    [Bit hızı], $R$, [100 kbps ± %1], [12–14.5 kbps ± %1],
    [Bit süresi], $Y$, [10 µs ± %2.5], [$1\/R$ ± %2.5],
    [½ bit süresi], $X$, [5 µs ± %5], [$Y\/2$ ± %5],
    [Yükselme süresi], $t_r$, [1.5 µs ± 0.5 µs], [10 µs ± 5 µs],
    [Düşme süresi], $t_f$, [1.5 µs ± 0.5 µs], [10 µs ± 5 µs],
    botrule,
  ),
  caption: [ARINC-429 dalga formu zaman parametreleri @aim-tutorial.],
) <tab:dalga>

== Ölçüm noktaları <sec:olcum>

Hesabın en hassas girdisi, $X$ ve $Y$ sürelerinin dalga formunun hangi noktasından ölçüldüğüdür. @aim-tutorial s. 12'deki şekil vektörel çizimdir; çizgilerin koordinatları PDF'ten doğrudan okunarak ölçüm noktaları belirlenmiştir (@tab:koordinat). Yükselme ve düşme süresi okları rampanın %10 ve %90 kesişimlerine, ½ bit süresi ve bit süresi okları ise rampaların *başladığı köşelere* oturmaktadır.

#figure(
  table(
    columns: (auto, auto, 1fr),
    align: (left, center, left),
    toprule,
    table.header([*Şekildeki öğe*], [*$x$ aralığı (pt)*], [*Dalga formundaki karşılığı*]),
    midrule,
    [Rampa köşeleri], [162–207, 270–315], [Yükselen ve düşen rampanın %0 ve %100 köşeleri],
    [Yükselme süresi oku], [167–204], [Yükselen kenarın %10 ve %90 noktaları (166.5; 202.5)],
    [Düşme süresi oku], [274–310], [Düşen kenarın %90 ve %10 noktaları (274.5; 310.5)],
    [½ bit süresi oku], [162–270], [Yükselen rampanın başı → düşen rampanın başı],
    [Bit süresi oku], [162–378], [Yükselen rampanın başı → sonraki bitin rampa başı],
    botrule,
  ),
  caption: [@aim-tutorial s. 12 şeklinden okunan vektör koordinatları.],
) <tab:koordinat>

Buradan raporda ve uygulamada *ARINC-429 standart tanımı* olarak adlandırılan ölçüm tanımı elde edilir (@fig:olcum). Yükselen rampanın başlangıç anı $t_(R 0)$, düşen rampanın başlangıç anı $t_(F 0)$ ve bir sonraki bitin rampa başı $t'_(R 0)$ ile gösterilirse:

$ X = t_(F 0) - t_(R 0), quad quad Y = t'_(R 0) - t_(R 0) $ <eq:xy>

$ t_r = t(0.9 A) - t(0.1 A) quad "(yükselen)", quad quad t_f = t(0.1 A) - t(0.9 A) quad "(düşen)" $ <eq:trtf>

%10–%90 tanımı yalnız yükselme ve düşme süreleri için geçerlidir; $X$ ve $Y$ rampaların başlangıç köşelerinden ölçülür.

#figure(
  image("fig/f01_olcum_tanimlari.svg", width: 100%),
  caption: [ARINC-429 standart ölçüm tanımları (@aim-tutorial s. 12 şeklinin ölçekli karşılığı, HS nominal). Kareler $X$ ve $Y$'nin referans noktalarını, daireler $t_r$ ve $t_f$'nin %10 / %90 noktalarını gösterir.],
) <fig:olcum>

// ================================================================== 3 IP ÇEKİRDEĞİ
= FPGA IP çekirdeği <sec:ip>

== Genel mimari

IP çekirdeği (`arinc429_ip`, sürüm 2.1.0), AXI4-Lite arayüzü üzerinden yapılandırılan ve okunan, tek saat alanında çalışan bir FPGA tasarımıdır (@fig:ip). Dört bölümden oluşur:

- Verici (TX) kanalı: veri paketini oluşturur, gönderim zamanını belirler ve hattı sürer.
- Verici geri okuma (TX BIT) kanalı: verici hattını kart üzerindeki ayrı bir hat alıcı ile dinler ve gönderilen her veri paketini geri okunan değerle karşılaştırır.
- Alıcı (RX) kanalları: sentez öncesinde 0 ile 16 arasında seçilebilen sayıda bağımsız alıcı.
- Ortak bloklar: reset senkronizörü ve bütün kayıtlarda ortak zaman tabanı olarak kullanılan 64 bit zaman damgası.

AXI4-Lite arayüzü, AXIL Studio aracı ile yazmaç haritasından otomatik üretilir. Yazmaç haritasının tek kaynağı uygulama ile paylaşılan `a429/ipmap.py` dosyasıdır; böylece donanım, uygulama ve simülatör her zaman aynı haritayı kullanır. IP çekirdeği `IP_ID`, `IP_VERSION`, `CAPS`, `CAPS_MEM` ve `CLK_HZ` yazmaçlarıyla kimliğini, kanal sayısını, bellek derinliklerini ve sistem saatini bildirir; uygulama bu bilgilerle kendini IP çekirdeğine uyarlar.

#figure(
  image("fig/f10_ip_mimari.svg", width: 100%),
  caption: [FPGA IP çekirdeğinin blok yapısı.],
) <fig:ip>

== Yapılandırma kümeleri

Her alıcı ve verici kanalı üç yapılandırma kümesinden birini kullanır: sistem saatine göre hesaplanmış *yüksek hız (HS)* ve *düşük hız (LS)* ön ayarları ile yazmaçlardan yazılan *kullanıcı tanımlı (Custom)* küme. Seçim `CFG.SEL` alanıyla yapılır ve `CFG.APPLY` ile uygulanır. Alıcı yeni yapılandırmayı yalnızca veri paketi almıyorken devreye alır; verici ise gönderim sürüyorsa paket bitene kadar bekler. Böylece yapılandırma değişikliği yarım kalmış bir veri paketini bozmaz. Etkin değerler `ACT_*` yazmaçlarından geri okunabilir; uygulama bu sayede kartta etkin olan yapılandırmanın beklenen değerlerle eşleştiğini doğrular (@fig:s-aktif). Bu yapı, kabul sınırlarının ve anlık bozulma toleranslarının FPGA yeniden programlanmadan, çalışma sırasında değiştirilmesini sağlar.

#figure(
  table(
    columns: (auto, 1fr),
    align: (left, left),
    toprule,
    table.header([*Yazmaç*], [*Alanlar*]),
    midrule,
    [`RXn_CUST_PULSE`], [`MIN`, `MAX`: kabul edilen en kısa ve en uzun HIGH/LOW süresi (clk)],
    [`RXn_CUST_BIT`], [`MIN`, `MAX`: kabul edilen en kısa ve en uzun bit süresi (clk)],
    [`RXn_CUST_NOISE`], [`PULSE_ERR`, `NULL_ERR`: HIGH/LOW ve NULL kısmında izin verilen anlık bozulma süresi (clk)],
    [`RXn_CUST_FILTER`], [`GLITCH_SIZE`: anlık bozulma filtre boyutu; `GAP_ERR`: boşlukta izin verilen bozulma süresi (clk)],
    [`TX_CUST_TIMING`], [`PULSE_DUR`, `NULL_DUR`: vericinin ürettiği HIGH/LOW ve NULL süreleri (clk)],
    [`RXn_CFG`, `TX_CFG`], [`SEL`: HS / LS / kullanıcı tanımlı seçimi; `APPLY`: uygulama komutu],
    botrule,
  ),
  caption: [Zamanlama ile ilgili başlıca yapılandırma yazmaçları. Pulse ve Null adları yalnız yazmaç alanlarında geçer.],
) <tab:reg>

== Alıcı kanalı ve bit süresi denetimi <sec:cozucu>

Alıcı kanalında sinyal sırasıyla senkronizör, anlık bozulma filtresi, çözücü ve kayıt birimi üzerinden geçer. Senkronizör ve filtre her kenarı aynı sabit süre kadar geciktirdiğinden çözücünün ölçtüğü süreler hattaki sürelerle aynı kalır. Filtre, hattın anlık bozulmalı kaldığı toplam süreyi saat çevrimi cinsinden tutar; bu değer bitin HIGH/LOW kısmında, NULL kısmında veya paketler arası boşlukta ilgili toleransla karşılaştırılır.

Çözücü her bit için tek bir sayaç tutar. Sayaç bitin HIGH/LOW kısmının ilk saat çevriminde başlar ve NULL kısmında sıfırlanmadan saymaya devam eder; bir sonraki bit başladığında sayaç doğrudan bit süresini gösterir. Çözücüye yüklenen süre sınırları yalnızca dört tanedir: HIGH/LOW süresi için `min_pulse` ve `max_pulse`, bit süresi için `min_bit` ve `max_bit` (@tab:cozucu). NULL süresi için ayrı bir sınır yoktur.

#figure(
  table(
    columns: (auto, auto, 1fr),
    align: (left, left, left),
    toprule,
    table.header([*Bitin bölümü*], [*Koşul*], [*Hata bayrağı*]),
    midrule,
    [HIGH/LOW sürerken], [sayaç ≥ `max_pulse`], [`PULSE_STUCK`],
    [HIGH/LOW → NULL], [sayaç < `min_pulse`], [`PULSE_GLITCH`],
    [NULL → sonraki bit], [sayaç < `min_bit`], [`BIT_EARLY`],
    [NULL sürerken], [sayaç ≥ `max_bit`], [`BIT_TIMEOUT`],
    [32. bitten sonra], [≥ 4 · `min_bit` NULL], [veri paketi tamamlanır; boşluk ölçülür],
    botrule,
  ),
  caption: [Alıcı çözücüsünün süre denetimleri.],
) <tab:cozucu>

Ölçülen HIGH/LOW süresi $p$ ve NULL süresi $n$ (saat çevrimi) ile gösterilirse, bir bitin kabul koşulu şudur:

$ C_"minP" <= p <= C_"maxP", quad quad C_"minB" <= p + n <= C_"maxB" $ <eq:kabul>

Buradan NULL süresi için ölçülen HIGH/LOW süresine bağlı bir sınır elde edilir:

$ C_"minB" - p <= n <= C_"maxB" - p $ <eq:nullsinir>

HIGH/LOW süresi uzadıkça NULL için kalan pay aynı ölçüde daralır; bitin toplam süresi ise her durumda ARINC-429'un ±%2.5'lik bit süresi toleransından türetilen sınırla denetlenir. Bu yaklaşım standardın bit tanımıyla (@eq:xy) tutarlıdır: standart $X$ ve $Y$'yi sınırlar, NULL süresini ayrıca sınırlamaz. IP çekirdeğinin birim testleri, sınır değerlerinin tam değerinde kabul edildiğini ve bir saat çevrimi dışında reddedildiğini doğrulamaktadır.

@fig:pn kabul bölgesini $(P, N)$ düzleminde gösterir. Mavi paralelkenar çözücünün kabul bölgesini, koyu bant ise ARINC-429 ve hat alıcı zincirinin fiziksel olarak üretebileceği $(P, N)$ çiftlerini gösterir. Kesikli dikdörtgen, NULL için sabit bir sınır kullanılsaydı oluşacak bölgedir; bu bölge fiziksel bandı kapsar, ancak köşelerinde toplam bit süresi standart dışı olan çiftleri de kabul eder. Bit süresi üzerinden yapılan denetim bu köşeleri dışarıda bırakır.

#figure(
  image("fig/f08_pulse_null_bolgesi.svg", width: 100%),
  caption: [HIGH/LOW–NULL kabul bölgesi (50 MHz). Çözücünün kabul bölgesi @eq:kabul'den, fiziksel zarf @eq:pulse ve @eq:null'dan elde edilmiştir. Sabit NULL sınırı yalnız karşılaştırma amacıyla çizilmiştir.],
) <fig:pn>

32. bitin sonu hattan ayırt edilemez, çünkü bu bitin NULL kısmı doğrudan paketler arası boşluğa karışır. Çözücü bu bitin bitişini, 32. bitin HIGH/LOW süresi ile 31. bitin NULL süresinin toplamı olarak tahmin eder ve tahmini $[C_"minB", C_"maxB"]$ aralığına sınırlar; boşluk ölçümü bu tahmini bitişten başlar.

== Hata bayrakları ve kayıt biçimleri <sec:ip-hata>

Hatalar bit maskesi biçiminde kodlanır. Aynı saat çevriminde birden fazla kaynak hata verirse bayraklar birleştirilir ve hiçbir hata kaybolmaz (@tab:hata). Sekiz bayrak fiziksel hatalar için her alıcı kanalında, üç bayrak ise doğrulama hataları için yalnız verici geri okuma kanalında üretilir.

#figure(
  table(
    columns: (auto, auto, auto, 1fr),
    align: (center, left, left, left),
    toprule,
    table.header([*Bit*], [*Hata bayrağı*], [*Kaynak*], [*Anlamı*]),
    midrule,
    [0], [`BUS_FAULT`], [çözücü], [Hat geçersiz `11` durumunda],
    [1], [`NOISE_VIOLATION`], [çözücü], [Anlık bozulma süresi toleransı aştı],
    [2], [`GAP_VIOLATION`], [çözücü], [Paketler arası boşluk 4 bit süresinden kısa],
    [3], [`BIT_EARLY`], [çözücü], [Bit süresi `MIN_BIT`'ten kısa],
    [4], [`PULSE_GLITCH`], [çözücü], [HIGH/LOW süresi `MIN_PULSE`'tan kısa veya seviye değişti],
    [5], [`PULSE_STUCK`], [çözücü], [HIGH/LOW süresi `MAX_PULSE`'ı aştı],
    [6], [`BIT_TIMEOUT`], [çözücü], [Bit `MAX_BIT` içinde tamamlanmadı],
    [7], [`PARITY`], [çözücü], [Parity hatası; veri paketi geçerli sayılmaz],
    midrule,
    [8], [`WORD_MISMATCH`], [karşılaştırıcı], [Geri okunan veri paketi gönderilenden farklı],
    [9], [`NO_ECHO`], [karşılaştırıcı], [Gönderilen veri paketi zaman aşımı içinde geri okunmadı],
    [10], [`UNEXPECTED_WORD`], [karşılaştırıcı], [Beklenmeyen bir veri paketi alındı],
    botrule,
  ),
  caption: [Hata bayrakları. Bit 0–7 fiziksel hatalardır ve her alıcı kanalında, bit 8–10 doğrulama hatalarıdır ve yalnız verici geri okuma kanalında üretilir.],
) <tab:hata>

Her hata kaydı; hatanın türünü, oluştuğu bitin numarasını (32 = paketler arası boşluk), hataya ilişkin süreyi veya veri paketini ve zaman damgasını içerir (@tab:kayit). Bit diyagnostik kaydı ise her bitin HIGH/LOW ve NULL sürelerini ve her iki kısımdaki anlık bozulma süresini saat çevrimi cinsinden taşır. Bu kayıtlar, hattaki zamanlamanın harici bir ölçüm cihazı olmadan bit bit incelenmesini sağlar.

#figure(
  table(
    columns: (auto, auto, 1fr),
    align: (left, right, left),
    toprule,
    table.header([*Kayıt*], [*Genişlik*], [*İçerik*]),
    midrule,
    [Veri paketi], [144 bit], [zaman damgası · veri paketi · önceki boşluğun süresi · boşluktaki anlık bozulma],
    [Hata], [128 bit], [zaman damgası · hata bayrakları · bit numarası (32 = boşluk) · süre veya veri],
    [Bit diyagnostik], [64 bit], [HIGH/LOW süresi · HIGH/LOW bozulması · NULL süresi · NULL bozulması (clk)],
    botrule,
  ),
  caption: [Kayıt biçimleri.],
) <tab:kayit>

== Sayaçlar ve zaman damgası

Her alıcı kanalı, alınan geçerli veri paketlerini (`WORD_CNT`) ve oluşan hataları (`ERR_CNT`) sayar; kayıt birimi dondurulduğunda kaydedilemeyen olaylar `DROP_CNT` ile sayılır. Verici kanalı gönderilen veri paketlerini (`TX_WORD_CNT`), verici geri okuma kanalının karşılaştırıcısı ise eşleşen ve eşleşmeyen paketleri (`CHK_OK_CNT`, `CHK_ERR_CNT`) sayar. Bu sayaçlar, kayıt belleklerinin kapasitesinden bağımsız olarak arayüzün uzun süre boyunca izlenmesini sağlar.

Bütün kayıtlar aynı 64 bit zaman damgasını kullanır. Zaman damgası saat çevrimi sayar; 50 MHz'de çözünürlüğü 20 ns'dir. İki veri paketinin zaman damgaları arasındaki fark, gönderim periyodunu ve paketler arası boşluğu saat çevrimi doğruluğunda verir; geri döngü testlerinde vericinin periyodu bu yolla ölçülür (@sec:loop). Zaman damgasının alt yarısı okunduğunda üst yarısı aynı anda saklanır; böylece 64 bit değer tutarlı biçimde okunur.

== Verici kanalı ve hata enjeksiyonu

Verici kanalı üç seçiciyle yapılandırılır:

- Veri paketi kaynağı: Label, SDI, Data, SSM alanlarından ve seçilebilir Parity türünden paket oluşturan *paket oluşturucu* ya da doğrudan yazılan 32 bit değer.
- Gönderim tetiği: başlangıç gecikmesi, paketler arası süre ve paket sayısı ayarlanabilen *zamanlayıcı* ya da tek gönderim komutu.
- Hattı süren blok: HIGH/LOW, NULL ve boşluk sürelerini saat çevrimi doğruluğunda üreten *gönderici* ya da hattı doğrudan HIGH, LOW, NULL veya yüksek empedans durumuna getiren *hat zorlama* işlevi.

Bu seçiciler, verici kanalının bilerek hatalı sinyal üretmesini sağlar: ters Parity, standarttan kısa boşluk, alıcıyla uyumsuz bit hızı veya sınırın hemen içinde ya da dışında kalan HIGH/LOW süresi. Böylece alıcının her hata türünü doğru tespit edip etmediği sınanır (@sec:senaryo).

#figure(
  table(
    columns: (1fr, auto),
    align: (left, left),
    toprule,
    table.header([*Büyüklük*], [*Hatta (clk)*]),
    midrule,
    [HIGH/LOW ve NULL süreleri], [tam `PULSE_DUR` / `NULL_DUR`],
    [Paketler arası NULL (sürekli gönderim)], [`NULL_DUR + GAP_DUR`],
    [Paketler arası NULL (zamanlayıcı)], [`NULL_DUR + GAP_DUR + INTER_WORD_GAP`],
    [Zamanlayıcı periyodu], [`32 × (PULSE_DUR + NULL_DUR) + GAP_DUR + INTER_WORD_GAP`],
    botrule,
  ),
  caption: [Vericinin saat çevrimi doğruluğundaki zamanlaması.],
) <tab:tx-zaman>

== Verici geri okuma kanalı

Verici geri okuma (TX BIT) kanalı, verici hattını kart üzerindeki ayrı bir hat alıcı ile dinleyen bir alıcı kanalıdır. Vericinin gönderdiği her veri paketi, gönderim başladığında bir sıraya alınır; geri okunan her geçerli paket sıranın başındaki paketle karşılaştırılır. Uyuşmazlık, zaman aşımı ve beklenmeyen paket durumları ayrı hata bayraklarıyla kaydedilir (@tab:hata). Böylece verici zincirinin (FPGA, hat sürücü ve hat) doğru çalıştığı, harici bir cihaz gerekmeden sürekli olarak izlenebilir.

== Taşınabilirlik, kaynak kullanımı ve doğrulama

IP çekirdeği VHDL-93 ve VHDL-2008 ile derlenen, üretici kütüphanesi kullanmayan bir yapıdadır. Bellekler standart çıkarım şablonuyla yazılmıştır ve AMD Vivado, Intel Quartus ve Microchip Libero için bellek türü öznitelikleri birlikte bulunur. Kanal sayısı, bellek derinlikleri ve sistem saati üretim betiğiyle (`gen_axil_spec.py`) belirlenir; HS ve LS ön ayarları seçilen saat frekansına göre aynı hesap yöntemiyle yeniden hesaplanır.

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
  caption: [Kaynak kullanımı (AMD Vivado 2025.2, xc7a100t-1, yerleşim sonrası). 50 MHz hedefinde zamanlama kısıtları sağlanır.],
) <tab:kaynak>

IP çekirdeğinin işlevsel doğruluğu 20 VHDL birim/entegrasyon testi, AXI4-Lite arayüz testi, sentezlenmiş devre üzerinde verici → alıcı geri döngü testi ve 13 biçimsel (formal) ispat ile doğrulanmıştır. Biçimsel ispatlar; paket oluşturucunun bütün girişler için doğruluğunu, kayıt biriminin dondurma ve reset sırasında belleğe yazmamasını ve hata bayraklarını kaybetmemesini, vericinin geçersiz `11` hat durumunu hiçbir koşulda üretmemesini kapsar.

// ================================================================== 4 UYGULAMA
= #app-full <sec:app>

== Çalışma modları

Uygulama, AXIL Studio Debug Bridge üzerinden IP çekirdeğine erişen bir masaüstü uygulamasıdır. Seri bağlantı ve yazmaç erişimi Debug Bridge tarafından sağlanır. Üç çalışma modu bulunur:

- Bağlı mod: Debug Bridge üzerinden gerçek donanıma erişim.
- Çevrimdışı mod: yalnız yapılandırma hesabı ve kayıtlı ölçümlerin incelenmesi.
- Simülatör modu: IP çekirdeğinin yazmaç davranışını taklit eden dahili simülatörle, donanım olmadan arayüzün kullanımı. Bu rapordaki ekran görüntüleri bu modda, simülatörün ürettiği örnek verilerle alınmıştır.

Uygulama beş sekmeden oluşur: *Config* (yapılandırma ve hesap), *Kontrol* (yükleme, okuma ve verici kontrolü), *RX Okunan Veriler* (kayıtların analizi), *TX Gönderilen Veriler* (gönderim geçmişi ve verici geri okuma) ve *Test* (otomatik test senaryoları). Sekme adları uygulamadaki adlarıyla verilmiştir.

== Yapılandırma ve sınırların hesabı <sec:app-config>

Config sekmesi (@fig:s-config), test senaryosunun bileşen profillerinden oluşturulduğu ve kabul sınırlarının hesaplandığı ekrandır. Sol panelde sistem saati ve toleransı; alıcı için ARINC hız profili, hat alıcı entegresi, FPGA giriş standardı, test toleransı ve anlık bozulma filtresi ayarları; verici için ARINC hız profili, hat sürücü entegresi ve FPGA çıkış standardı seçilir. Her değişiklikte hesap yeniden yapılır. Sağ panelde tutarlılık kontrollerinin sonuçları ve hesaplanan yazmaç değerleri, Debug Bridge'deki yazmaç adları ve adresleriyle birlikte listelenir.

#figure(
  shot("s01_config_rx_kontroller"),
  caption: [Config sekmesi: bileşen profilleri (sol), alıcı tutarlılık kontrolleri ve hesaplanan alıcı yazmaç değerleri (sağ).],
) <fig:s-config>

Her bileşen profili ayrı bir pencereden tanımlanır (@fig:s-profil). ARINC profilleri bit hızı aralığını, bit süresi ve ½ bit süresi toleranslarını, kenar eğimlerini ve alıcı girişindeki genlik aralığını; hat alıcı profili eşik gerilimlerini, yayılım gecikmelerini, çıkış geçiş sürelerini ve besleme aralığını içerir. ½ bit süresinin ölçüm referansı da bu pencerede seçilir (@sec:xref). Yeni bir entegre, yalnızca datasheet değerlerinin bu pencerelere girilmesiyle tanımlanır.

#figure(
  grid(columns: 1, row-gutter: 6pt,
    shot("s07_dlg_arinc_profilleri"),
    grid(columns: (1fr, 1fr), column-gutter: 6pt, shot("s08_dlg_alici_entegre"), shot("s11_dlg_line_driver")),
  ),
  caption: [Bileşen profilleri: ARINC hız profilleri ve ½ bit süresi ölçüm referansı (üstte), hat alıcı profili (altta solda) ve hat sürücü profili (altta sağda).],
) <fig:s-profil>

Hesabın bütün ara sonuçları en kötü durum köşeleri (MIN / NOM / MAX) için ayrı bir sekmede listelenir (@fig:s-ara). Bir satıra çift tıklandığında o değerin formülü, sembollerin tanımları ve sayısal sonucu bir pencerede gösterilir (@fig:s-formul). Böylece her yazmaç değerinin nasıl elde edildiği uygulama içinden izlenebilir ve test ayarları gözden geçirme süreçlerinde gerekçelendirilebilir.

#figure(
  shot("s02_config_rx_ara_hesaplar"),
  caption: [Hesabın ara sonuçları: eşik sapmaları, kenar gecikmeleri ve FPGA'da görülen süreler.],
) <fig:s-ara>

#figure(
  grid(columns: (1fr, 1fr), column-gutter: 6pt, shot("s04_formul_pulse"), shot("s05_formul_esik")),
  caption: [Formül pencereleri: FPGA'da görülen HIGH/LOW süresi (solda) ve yükselen kenar eşik sapması (sağda).],
) <fig:s-formul>

Verici tarafında aynı ekran, FPGA çıkışından hat sürücü üzerinden hatta kadar olan zincirin hesabını ve verici yazmaç değerlerini gösterir (@fig:s-tx).

#figure(
  shot("s06_config_tx"),
  caption: [Config sekmesi, verici: tutarlılık kontrolleri ve verici yazmaç değerleri.],
) <fig:s-tx>

== Grafiksel analiz

Tek bit analizi grafikleri; analog giriş rampasını, hat alıcı eşiklerini, eşik kesişim anlarını ve FPGA'da görülen sinyali MIN, NOM ve MAX köşeleri için birlikte gösterir (@fig:s-tekbit). Grafik; ½ bit süresinin ölçüm noktalarını, yükselme ve düşme sürelerini ve gecikmeleri ölçü oklarıyla işaretler; alt kısımda fiziksel HIGH/LOW süresi ile test toleransı ve saat toleransı eklenmiş yazmaç değerini karşılaştırır. Verici için de FPGA çıkışı ile hat sürücü çıkışı aynı biçimde çizilir.

#figure(
  grid(columns: 1, row-gutter: 6pt, shot("s12_grafik_rx_tek_bit_min"), shot("s15_grafik_tx_tek_bit")),
  caption: [Tek bit analizi: alıcı, en kısa HIGH/LOW köşesi (üstte) ve verici, nominal köşe (altta).],
) <fig:s-tekbit>

== Kontrol ve IP çekirdeği durumu <sec:app-kontrol>

Kontrol sekmesi (@fig:s-kontrol), yapılandırmanın IP çekirdeğine yüklendiği, kayıtların okunduğu ve vericinin canlı olarak kontrol edildiği ekrandır. Alıcı yapılandırması gönderildikten sonra geri okunarak doğrulanır; kartta etkin olan yapılandırma, beklenen yapılandırmayla alan alan karşılaştırılır (@fig:s-aktif).

#figure(
  shot("s17_kontrol"),
  caption: [Kontrol sekmesi: alıcı kanal kontrolü ve okuma kapsamı (solda), verici canlı kontrolü (sağda) ve işlem günlüğü.],
) <fig:s-kontrol>

=== IP çekirdeği durum kontrolü

IP çekirdeği durum kontrolü (@fig:s-ip), alıcı veya verici kanalının hiç kayıt tutmamasına ya da hata vermemesine yol açabilecek durumları karttan okuyarak listeler ve tek tıkla düzeltir:

- Kayıt birimi: kapalı veya dondurulmuş olması.
- Hat durumu: hattın sürekli geçersiz durumda kalması (hat alıcı çıkışının ters bağlanması, besleme eksikliği), çözücünün eşzamanlama beklemesi ve hatta hiç sinyal olmaması.
- Uyumluluk: IP çekirdeği sürümünün ve saat frekansının uygulamayla uyumu, verici bit süresinin alıcı kabul aralığında olması ve vericinin hat zorlama modunda bırakılmış olması.

#figure(
  shot("s19_ip_durumu", w: 82%),
  caption: [IP çekirdeği durum kontrolü: reset sonrası varsayılan durumda kayıt birimlerinin kapalı olduğu tespit edilmiş ve tek tıkla düzeltme önerilmiştir.],
) <fig:s-ip>

#figure(
  shot("s18_aktif_rx_config", w: 85%),
  caption: [Kartta etkin alıcı yapılandırmasının beklenen değerlerle karşılaştırılması.],
) <fig:s-aktif>

== Kayıtların analizi

Uygulama, IP çekirdeğinden okunan kayıtları RX Okunan Veriler sekmesinde beş görünümde sunar.

=== Veri paketi listesi

Veri paketi listesinde (@fig:s-word) uygulama her paketin alanlarını (Label, SDI, Data, SSM ve Parity biti), zaman damgasını, bir önceki paket ile arasındaki süreyi ve paketler arası boşluğu gösterir. Her hücre güncel yapılandırmadan alınan sınırlarla karşılaştırılarak geçti (yeşil) veya kaldı (kırmızı) olarak işaretlenir; hücrenin üzerine gelindiğinde kararın gerekçesi gösterilir.

#figure(
  shot("s20_rx_word_listesi"),
  caption: [Veri paketi listesi: alınan paketlerin alanları, zamanlaması ve geçti/kaldı değerlendirmesi.],
) <fig:s-word>

=== Dalga formu ve bit diyagnostik görünümleri

Dalga formu görünümü (@fig:s-dalga) seçilen veri paketini bit diyagnostik kayıtlarındaki ölçülen sürelerle, alan sınırları ve her bitin HIGH/LOW ve NULL süresiyle birlikte çizer. Bit diyagnostik görünümü (@fig:s-bit) her bitin HIGH/LOW, NULL ve bit süresini ve her kısımdaki anlık bozulma süresini listeler.

#figure(
  shot("s21_rx_word_dalga"),
  caption: [Dalga formu görünümü: bit diyagnostik kayıtlarından ölçülen sürelerle çizilmiş veri paketi ve alan sınırları.],
) <fig:s-dalga>

#figure(
  shot("s22_rx_bit_diagnostic"),
  caption: [Bit diyagnostik görünümü: her bitin ölçülen HIGH/LOW, NULL ve bit süreleri ile anlık bozulma süreleri.],
) <fig:s-bit>

=== Hata listesi ve istatistik görünümü

Hata listesi (@fig:s-hata) her hatanın zaman damgasını, türünü, oluştuğu biti ve verisini; istatistik görünümü ise hata oranını, toplam veri paketi ve hata sayılarını, bellek doluluğunu ve okumanın tutarlılık kontrollerini gösterir. Başarısız kontrollerde uygulama olası arıza nedenini de raporlar; örneğin kayıt biriminin kapalı olması, A/B hattının ters bağlanması veya hatta sinyal bulunmaması.

#figure(
  grid(columns: (1fr, 1fr), column-gutter: 6pt, shot("s23_rx_error_listesi"), shot("s24_rx_istatistik")),
  caption: [Hata listesi (solda) ve istatistik ile okuma tutarlılığı kontrolleri (sağda).],
) <fig:s-hata>

== Verici kontrolü ve geri okuma

Verici canlı kontrol paneli (@fig:s-txcanli); veri paketinin alanlardan veya doğrudan 32 bit olarak oluşturulmasını, Parity türünün seçilmesini, zamanlayıcının başlangıç gecikmesi, periyot ve paket sayısıyla başlatılmasını ve hattın HIGH, NULL, LOW veya yüksek empedans durumuna getirilmesini sağlar. Gönderim geçmişi ve verici geri okuma kanalının sayaçları TX Gönderilen Veriler sekmesinde izlenir (@fig:s-txgonder).

#figure(
  shot("s25_tx_canli_kontrol"),
  caption: [Verici canlı kontrolü: paket oluşturucu, zamanlayıcı ve hat zorlama.],
) <fig:s-txcanli>

#figure(
  shot("s26_tx_gonderilen"),
  caption: [TX Gönderilen Veriler: gönderim geçmişi ve verici geri okuma sayaçları.],
) <fig:s-txgonder>

== Proje ve kayıt dosyaları

Yapılandırma, bütün ölçüm oturumları ve gönderim geçmişi tek bir proje dosyasında (`.a429proj`) saklanır; yapılandırma (`.a429cfg`) ve tek ölçüm oturumu (`.a429read`) ayrıca dışa aktarılabilir. Test sonuçları metin veya JSON raporu olarak kaydedilir. Böylece bir test senaryosu, bütün ayarları ve sonuçlarıyla birlikte arşivlenebilir ve yeniden yürütülebilir.

// ================================================================== 5 ZAMANLAMA
= Zamanlama analizi ve hesaplamalar <sec:zaman>

Bu bölümde alıcı çözücüsüne yüklenen sınırlar ve vericinin hatta ürettiği süreler hesaplanır. Hesap sinyal zincirini dört kaynakta inceler (@fig:zincir): eşik sapması, kenar gecikmesi, FPGA giriş eşiği ve saat çözünürlüğü. Her adımın sonucu uygulamada ara sonuçlar ve formül pencereleri olarak gösterilir (@fig:s-ara, @fig:s-formul).

#figure(
  image("fig/f03_sinyal_zinciri.svg", width: 100%),
  caption: [ARINC-429 hattından alıcı çözücüsüne sinyal zinciri ve her aşamanın süreye etkisi.],
) <fig:zincir>

== Model varsayımları <sec:varsayim>

/ V1 — Doğrusal rampa: Hat kenarları doğrusal kabul edilir. Gerçek kenar RC karakterli olabilir; %10–%90 tanımı bu farkı sınırlar.
/ V2 — Rampa oranı: Doğrusal bir rampada %10–%90 aralığı tam rampanın $k = 0.8$'idir. Bu nedenle tam rampa süreleri $T_r = t_r \/ k$ ve $T_f = t_f \/ k$'dır; HS nominal için $T_r = 1.5 \/ 0.8 = 1.875$ µs.
/ V3 — Kablo: Hat uzunluğu, bağlantı kolu ve alıcı sayısı ayrıca modellenmez; etkileri $A_"MIN"…A_"MAX"$ = 6.5…13 V genlik aralığı ve eğim toleransıyla kapsanır.
/ V4 — En kötü durum: Her süre için üç durum hesaplanır: bütün etkilerin HIGH/LOW süresini kısalttığı $P_"min"$, tipik değerlerin kullanıldığı NOM ve bütün etkilerin uzattığı $P_"max"$.

== Alıcı (RX) sınırlarının hesabı <sec:rx>

=== Bit süresi ve ½ bit süresi sınırları

Standardın izin verdiği en kısa ve en uzun $Y$ ve $X$ süreleri, bit hızı aralığının uçlarından ve bağıl toleranslardan elde edilir ($R$ kbps cinsinden olduğundan $1000\/R$ süreyi µs olarak verir):

$ T_("bit,MIN") = 1000 / R_"MAX" (1 - delta_"bit"), quad T_("bit,NOM") = 1000 / R_"NOM", quad T_("bit,MAX") = 1000 / R_"MIN" (1 + delta_"bit") $ <eq:tbit>

$ T_(1\/2,"MIN") = 1000 / (2 R_"MAX") (1 - delta_(1\/2)), quad T_(1\/2,"NOM") = T_("bit,NOM") / 2, quad T_(1\/2,"MAX") = 1000 / (2 R_"MIN") (1 + delta_(1\/2)) $ <eq:thalf>

En yüksek hız MIN sınırına, en düşük hız MAX sınırına yazılır; çünkü düşük hız profilinde (12–14.5 kbps) alıcı aralıktaki her hızı kabul etmek zorundadır. ±%1'lik hız toleransı ayrıca eklenmez: HS'te 100 kbps ± %1 bit süresini 9.90–10.10 µs yapar ve bu aralık ±%2.5'lik $Y$ sınırının (9.75–10.25 µs) içindedir.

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
  caption: [Bit süresi ve ½ bit süresi sınırları (µs).],
) <tab:tbit>

=== ½ bit süresinin ölçüm referansı <sec:xref>

Eşik sapmasının hesabı, $X$'in rampa üzerinde nerede başlayıp bittiğine bağlıdır. Bu bilgi iki katsayıyla ifade edilir: $c_r$, $X$'in başladığı noktanın yükselen rampa üzerindeki konumu (tam rampanın oranı olarak); $c_f$, $X$'in bittiği noktanın düşen geçişteki seviyesi ($A$'ya oranı). Uygulama iki seçenek sunar (@tab:cref); varsayılan *ARINC 429 Standart* seçeneği @sec:olcum'deki tanımın doğrudan karşılığıdır.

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
  caption: [½ bit süresi ölçüm referansı seçenekleri (seçenek adları uygulamadaki gibidir).],
) <tab:cref>

=== Eşik sapması <sec:esik>

Zaman başlangıcı yükselen rampanın başı ($t_(R 0) = 0$) alınsın. Giriş $T_r$ sürede 0'dan $A$'ya doğrusal olarak yükselir; hat alıcının veri (ONE/ZERO) kararını verdiği an girişin $V_1$'i geçtiği andır:

$ t_"on" = V_1 / A dot T_r = V_1 / A dot t_r / k $ <eq:ton>

Yükselen kenarda $X$, $c_r T_r$ anında başlar; hat alıcı HIGH/LOW kısmını bu noktadan $(V_1\/A - c_r) T_r$ sonra başlatır ve süre bu kadar kısalır. Düşen kenarda ise $X$, düşen geçişin $c_f$ seviyesinde biter; düşen rampa bu noktadan $(1 - c_f) T_f$ önce başlar. Giriş $V_N$'nin altına rampa başından $(1 - V_N\/A) T_f$ sonra iner; bu an $X$'in bitişinden $(c_f - V_N\/A) T_f$ sonradır ve süre bu kadar uzar:

$ x = V_1 / A - c_r, quad E_r = -x dot t_r / k ; quad quad y = c_f - V_N / A, quad E_f = y dot t_f / k $ <eq:esik>

ARINC-429 standart tanımında ($c_r = 0$, $c_f = 1$) @eq:esik şu biçime indirgenir:

$ E_r = - V_1 / A dot t_r / k, quad quad E_f = (1 - V_N / A) dot t_f / k $ <eq:esik-std>

Yani $|E_r|$ yükselen rampa başından $V_1$ eşiğine kadar, $E_f$ ise düşen rampa başından $V_N$ eşiğine kadar geçen süredir (@fig:esik-hs).

En kötü köşeler şöyle seçilir: $P_"min"$ için $x$ en büyük, $y$ en küçük seçilir; $P_"max"$ için tersi. Eğim için her iki uç denenir ve süreyi en çok kısaltan veya uzatan sonuç alınır; böylece $x$ veya $y$'nin işareti ne olursa olsun doğru uç seçilmiş olur (@tab:kose). HI-8591'in parametreleri @tab:hi8591'de, HS için sayısal çözüm @tab:esik-hs'de verilmiştir.

#figure(
  table(
    columns: (auto, 1fr, 1fr, auto),
    align: (left, left, left, left),
    toprule,
    table.header([*Durum*], [$x$], [$y$], [*Eğim seçimi*]),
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
  caption: [HI-8591 hat alıcı parametreleri. Kalın değerler datasheet garantisidir. Varsayılan köşelerde $V_1 - V_N$ farkı 2.5 V ve 3.0 V olup datasheet'teki en az 2 V histerezisle çelişmez.],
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
  caption: [HS eşik sapması, ARINC-429 standart tanımı ($c_r = 0$, $c_f = 1$).],
) <tab:esik-hs>

$P_"min"$ köşesinde $V_(1,"MAX") = A_"MIN" = 6.5$ V'tur ($x = 1$): hat alıcı HIGH/LOW kısmını ancak rampanın tepesinde tanır. Hem ARINC-429 hem HI-8591 bu noktayı garanti ettiğinden $P_"min"$ bu sınırın ötesine geçemez. LS 12.5 kbps için aynı $x$ ve $y$ değerleriyle (eğimler 5/10/15 µs) $E_r = -18.750 \/ -7.500 \/ -2.644$ µs ve $E_f = 2.404 \/ 8.375 \/ 15.144$ µs bulunur (@fig:esik-ls).

#figure(
  image("fig/f04_rx_esik_hs.svg", width: 100%),
  caption: [HS: giriş rampası, hat alıcı eşikleri ve FPGA'da görülen sinyal. Kareler $X$'in ölçüm noktalarını, siyah daireler eşik kesişimlerini gösterir. Alt izler, $D_r$ ve $D_f$ gecikmeleri eklenmiş FPGA girişidir.],
) <fig:esik-hs>

#figure(
  image("fig/f05_rx_esik_ls.svg", width: 100%),
  caption: [LS 12.5 kbps için @fig:esik-hs'nin karşılığı.],
) <fig:esik-ls>

=== FPGA giriş eşiğinin konumu

Hat alıcı çıkışı 0'dan VCC'ye salınır; FPGA kenarı $V_"IL,MAX"$ ile $V_"IH,MIN"$ arasındaki bir noktada algılar. Eşiğin salınıma oranı üç köşe için:

$ v_"low" = V_"IL" / V_"CC,MAX", quad quad v_"NOM" = (V_"IL" + V_"IH") / (2 V_"CC,NOM"), quad quad v_"high" = V_"IH" / V_"CC,MIN" $ <eq:v>

LVCMOS33 @jesd8c için $v_"low" = 0.8\/3.63 = 0.22039$, $v_"NOM" = 1.4\/3.3 = 0.42424$ ve $v_"high" = 2.0\/2.97 = 0.67340$'tır. $P_"min"$'de her iki kenarda aynı fiziksel eşik ($v_"high"$) kullanılır: yükselen kenar geç, düşen kenar erken algılanır. $P_"max"$'ta $v_"low"$ kullanılır.

=== Kenar gecikmesi

@hi8591 Figure 3, $t_"PLH"$ ve $t_"PHL"$'yi diferansiyel giriş kenarından çıkış kenarına kadar tanımlar, ancak yüzde seviyesi belirtmez. Model bu gecikmeyi karşılaştırıcının eşik geçiş anından çıkışın %50 noktasına kadar yorumlar: datasheet test koşulunda giriş eğimi verilmemiştir ve giriş eğiminden bağımsız tek anlamlı başlangıç noktası eşiğin geçildiği andır; girişin eğime bağlı kısmı @sec:esik'te hesaplanmıştır.

Çıkış, $t$ ($t_"rr"$ veya $t_"fr"$, %10–%90) sürede doğrusal geçer ve tam rampası $t\/0.8$'dir. FPGA eşiği $v$, %50 noktasından $(v - 0.5) t\/0.8$ sonra (yükselen kenar) veya önce (düşen kenar) yer alır. Çıkış rampası eşik anından önce başlayamayacağından %50 noktası en erken $0.5 t\/0.8$ anındadır:

$ G_r (t_P, t, v) = max(t_P, (0.5 t) / 0.8) + ((v - 0.5) t) / 0.8, quad quad G_f (t_P, t, v) = max(t_P, (0.5 t) / 0.8) + ((0.5 - v) t) / 0.8 $ <eq:g>

$G$, $t$'ye göre parçalı doğrusal ve dış bükeydir (@fig:gecikme). Bu nedenle maksimumu aralığın uçlarında, minimumu ise uçlarda veya kırılma noktasında ($t = 1.6 t_P$) bulunur; hesap yöntemi bu noktaları açıkça dener. $P_"min"$ için $D_r$ büyük ve $D_f$ küçük, $P_"max"$ için tersi seçilir (@tab:gecikme). Gecikmeler bit hızına bağlı değildir.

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

=== FPGA'da görülen HIGH/LOW, NULL ve bit süreleri

Önceki adımlarda belirlenen sapmalar birleştirilerek FPGA'nın ölçeceği HIGH/LOW süresi elde edilir:

$ P = T_(1\/2) + E_r + E_f + D_f - D_r $ <eq:pulse>

Bit süresi gecikmelerden etkilenmez, çünkü ardışık iki yükselen kenar aynı gecikmeyle kayar:

$ B = T_"bit" $ <eq:bit>

NULL süresi çözücüde ayrıca sınırlanmaz (@sec:cozucu); türetilmiş sınırları, bit süresi ve HIGH/LOW süresi sınırlarının en kötü birleşiminden hesaplanır ve yalnızca anlık bozulma toleranslarında ve tutarlılık kontrollerinde kullanılır:

$ N_"MIN" = max(0, B_"MIN" - P_"MAX"), quad N_"NOM" = B_"NOM" - P_"NOM", quad N_"MAX" = B_"MAX" - P_"MIN" $ <eq:null>

#figure(
  image("fig/f07_pulse_butcesi.svg", width: 100%),
  caption: [HIGH/LOW süresinin bileşenleri, @eq:pulse: (a)–(c) HS, (d)–(f) LS 12.5 kbps. Gri sütun $T_(1\/2)$, mavi sütunlar süreyi uzatan, turuncu sütunlar kısaltan etkilerdir.],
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

=== Test toleransı ve saat çözünürlüğü

µs cinsinden sınırlar, sınırdaki geçerli bir bit hiçbir koşulda reddedilmeyecek biçimde saat çevrimine çevrilir. Önce sınır $epsilon$ kadar genişletilir, ardından saat toleransının en kötü yönü uygulanır:

$ f_"lo" = f (1 - "ppm" / 10^6), quad quad f_"hi" = f (1 + "ppm" / 10^6) $ <eq:fclk>

$ C_"MIN" = floor(S_"MIN" (1 - epsilon) dot f_"lo"), quad quad C_"MAX" = ceil(S_"MAX" (1 + epsilon) dot f_"hi") $ <eq:clk>

Burada $S$ sınırı oluşturan süredir ($P$, $B$ veya $N$). MIN sınırında $f_"lo"$ ve aşağı yuvarlama kullanılır, çünkü saat yavaşsa aynı süre daha az çevrimle sayılır ve aşağı yuvarlama kabul aralığını genişletir; MAX sınırında simetrik olarak $f_"hi"$ ve yukarı yuvarlama kullanılır. 50 MHz ve ±50 ppm için $f_"lo" = 49.9975$ MHz, $f_"hi" = 50.0025$ MHz'dir. Bu değerler uygulamada da listelenir (@fig:s-sure).

#figure(
  table(
    columns: (auto, 1fr, 1fr, auto),
    align: (left, left, left, right),
    toprule,
    table.header([*HS*], [*µs ($epsilon$ dahil)*], [*$times f$*], [*clk*]),
    midrule,
    [En kısa HIGH/LOW], [$1.71993 dot 0.95 = 1.63394$], [$times 49.9975 = 81.69$], [*81*],
    [En uzun HIGH/LOW], [$7.75786 dot 1.05 = 8.14575$], [$times 50.0025 = 407.31$], [*408*],
    [En kısa bit], [$9.75 dot 0.95 = 9.2625$], [$times 49.9975 = 463.10$], [*463*],
    [En uzun bit], [$10.25 dot 1.05 = 10.7625$], [$times 50.0025 = 538.15$], [*539*],
    midrule,
    [En kısa NULL (türetilmiş)], [$1.99214 dot 0.95 = 1.89253$], [$times 49.9975 = 94.62$], [94],
    [En uzun NULL (türetilmiş)], [$8.53007 dot 1.05 = 8.95657$], [$times 50.0025 = 447.85$], [448],
    botrule,
  ),
  caption: [HS saat çevrimi sınırları. Üst dört satır çözücü yazmaçlarına (`min_pulse`, `max_pulse`, `min_bit`, `max_bit`) yazılır; NULL satırları yalnız türetilmiş sınırlarda kullanılır.],
) <tab:clk>

#figure(
  shot("s03_config_rx_sureler"),
  caption: [Uygulamada test toleransı ve saat toleransı eklenmiş süreler ve saat çevrimi karşılıkları (@tab:clk ile aynı değerler).],
) <fig:s-sure>

LS 12.5 kbps için en kısa/en uzun HIGH/LOW süresi 980/2915, en kısa/en uzun bit süresi 3704/4306 clk; türetilmiş en kısa/en uzun NULL süresi 1067/3222 clk'tir.

=== Türetilen sınırlar <sec:turetilen>

Paketler arası boşluk eşiği ve anlık bozulma toleransları yukarıdaki değerlerden türetilir (@tab:turetilen). Bozulma filtresi oranı (0.25) ve tolerans oranları (0.10) tasarım tercihidir ve uygulamada değiştirilebilir.

#figure(
  table(
    columns: (auto, 1fr, auto, auto),
    align: (left, left, right, right),
    toprule,
    table.header([*Değer*], [*Formül*], [*HS*], [*LS 12.5k*]),
    midrule,
    [Boşluk eşiği], [$C_"gap" = 4 C_"minB"$], [1852], [14816],
    [Anlık bozulma filtresi], [$max(1, floor(0.25 dot C_"minP"))$], [20], [245],
    [HIGH/LOW bozulma toleransı], [$floor(0.10 dot C_"minP")$], [8], [98],
    [NULL bozulma toleransı], [$floor(0.10 dot C_"minN")$], [9], [106],
    [Boşluk bozulma toleransı], [$floor(0.10 dot C_"gap")$], [185], [1481],
    botrule,
  ),
  caption: [Türetilen sınırlar (clk, 50 MHz).],
) <tab:turetilen>

Boşluk eşiğinin $4 C_"minB"$ seçilmesinin gerekçesi şudur: @eq:nullsinir'e göre veri paketi içindeki bir NULL en fazla $C_"maxB" - C_"minP"$ sürebilir (HS'te $539 - 81 = 458$ clk, yaklaşık 0.9 bit). Gerçek bir boşluk ise en az dört bittir; $4 C_"minB" = 1852$ clk eşiği bu iki durumu güvenle ayırır.

=== Tutarlılık kontrolleri <sec:kontroller>

Uygulama her hesapta @tab:kontrol'deki koşulları denetler ve sonuçları Config sekmesinde listeler (@fig:s-config). HIGH/LOW kısmında düz bölge koşulu, ARINC-429 standart tanımında yükselen rampanın düşen rampa başlamadan tamamlanması, yani $T_(1\/2,"MIN") > T_(r,"MAX")$ koşuluna indirgenir:

$ T_(1\/2,"MIN") - (1 - c_r) t_(r,"MAX") / k - (1 - c_f) t_(f,"MAX") / k > 0 $ <eq:duz>

#figure(
  table(
    columns: (1fr, auto, auto),
    align: (left, left, left),
    toprule,
    table.header([*Koşul*], [*İfade*], [*HS sonucu*]),
    midrule,
    [Hat alıcı en zayıf geçerli sinyali tanır], [$V_(1,"MAX") <= A_"MIN"$], [$6.5 <= 6.5$ ✓],
    [Eşikler çakışmaz], [$V_(N,"MAX") < V_(1,"MIN")$], [$4.0 < 5.5$ ✓],
    [HIGH/LOW kısmında düz bölge vardır], [@eq:duz], [$4.75 - 2.5 = 2.25$ µs ✓],
    [Bozulma filtresi geçerli biti silmez], [$C_"GF" < C_"minP"$, $C_"GF" < C_"minN"$], [$20 < 81$, $20 < 94$ ✓],
    [HIGH/LOW ve bit süresi sınırları ayrıktır], [en uzun HIGH/LOW < en kısa bit], [$8.15 < 9.26$ µs ✓],
    [Hat alıcı FPGA'yı doğru seviyede sürer], [$"VOH" >= V_"IH"$, $"VOL" <= V_"IL"$], [$2.4 >= 2.0$, $0.4 <= 0.8$ ✓],
    botrule,
  ),
  caption: [Alıcı tutarlılık kontrolleri. Varsayılan HS ve LS profillerinin tamamında koşullar sağlanır.],
) <tab:kontrol>

== Verici (TX) sürelerinin hesabı <sec:tx>

=== Saat çevrimi değerleri

Verici, bit süresini ve HIGH/LOW süresini nominal değerlerden yuvarlayarak üretir:

$ C_"bit" = max(2, "round"(T_("bit,NOM") f)), quad C_"pulse" = "round"(T_(1\/2,"NOM") f), quad C_"null" = C_"bit" - C_"pulse", quad C_"gap" = 4 C_"bit" $ <eq:txclk>

HS için bit/HIGH-LOW/NULL = 500/250/250 clk ve boşluk 2000 clk; LS 12.5 kbps için 4000/2000/2000 clk ve boşluk 16000 clk'tir. "Gecikme telafisi" seçeneği etkinse $C_"pulse"$ nominal $Delta_"drv" + Delta_"thr"$ kadar kısaltılır; "boşluk güvenlik payı" seçeneği etkinse $C_"gap" = ceil(4 T_"bit" f_"hi")$ olur.

=== Hattaki HIGH/LOW süresi

FPGA çıkışı $f_"lo"…f_"hi"$ aralığındaki bir saatle sayıldığından:

$ P_"FPGA" = (C_"pulse" / f_"hi", C_"pulse" / f, C_"pulse" / f_"lo") $ <eq:pfpga>

Hattaki HIGH/LOW süresi, FPGA süresine iki kaymanın eklenmesiyle bulunur:

$ P_"line" = P_"FPGA" + Delta_"thr" + Delta_"drv" $ <eq:pline>

$Delta_"thr"$, FPGA çıkış kenarı ile hat sürücü giriş eşiği arasındaki kaymadır. HI-8597, TX1IN girişini $V_"IL" = 0.3 V_"DD"$ ile $V_"IH" = 0.7 V_"DD"$ arasında algılar @hi8597; FPGA çıkış kenarı LVCMOS33 için 3 ns (%10–%90) varsayılır:

$ Delta_"thr" (v) = ((0.5 - v) t_(f,"FPGA") - (v - 0.5) t_(r,"FPGA")) / 0.8 $ <eq:dthr>

$v = 0.7$ için −1.5 ns, $v = 0.3$ için +1.5 ns elde edilir. $Delta_"drv" = t_"phlx" - t_"plhx"$ ise hat sürücünün gecikme asimetrisidir; datasheet yalnız 500 ns tipik değer verdiğinden asimetri ±150 ns varsayılır.

@hi8597 Figure 2, $t_"plhx"$'i TX1IN kenarından $V_"DIFF"$'in %10 noktasına, $t_"phlx"$'i ise düşen geçişin %10 noktasına (seviyenin %90'ı) kadar tanımlar. Dolayısıyla $P_"line"$ iki geçişin %10 noktaları arasındaki süredir. Bu bir datasheet tanımıdır ve ARINC-429 standart $X$ tanımıyla aynı değildir.

=== ARINC-429 standart tanımına dönüşüm

Yükselen rampa, %10 noktasından $0.1 T_r$ önce; düşen rampa, düşen geçişin %10 noktasından (%90 seviyesi) $0.1 T_f$ önce başlar. @eq:xy ile birlikte:

$ t_(R 0) = t_("on",10) - 0.1 T_r, quad quad t_(F 0) = t_("off",10) - 0.1 T_f $ <eq:tr0>

$ X_"line" = t_(F 0) - t_(R 0) = P_"line" + 0.1 (T_r - T_f) $ <eq:xline>

Aynı hat sürücü ve aynı eğim ayarında yükselen ve düşen kenar aynı RC devresinden geldiği için $T_r$ ve $T_f$ aynı köşeden alınır: en kısa süre en yavaş eğimle, en uzun süre en hızlı eğimle birlikte. Varsayılan HI-8597'de $t_(r,"drv") = t_(f,"drv")$ olduğundan $X_"line" = P_"line"$'dır (@tab:tx, @fig:tx).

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
    [$X_"line"$ (ARINC-429 standart)], [*4.84825*], [*5.00000*], [*5.15175*],
    [ARINC-429 $X$ sınırları], [4.75], [5.00], [5.25],
    botrule,
  ),
  caption: [HS hattaki ½ bit süresi (µs). LS 12.5 kbps için $X_"line"$ = 39.8465 / 40 / 40.1535 µs ve sınırlar 38–42 µs'dir.],
) <tab:tx>

#figure(
  image("fig/f09_tx_hat.svg", width: 100%),
  caption: [Verici zinciri: FPGA TX1IN çıkışı ve HI-8597 hat çıkışı, MIN / NOM / MAX. Daireler HI-8597'nin %10 ölçüm noktalarını gösterir; $X_"line"$ rampa başlarından ölçülür.],
) <fig:tx>

=== Eğim, düz bölgeler ve verici kontrolleri

HI-8597'nin eğim seçme girişi profile göre ayarlanır: $R > 14.5$ kbps ise 1.5 µs, aksi halde 10 µs eğim seçilir @hi8597. HIGH/LOW ve NULL kısımlarındaki düz bölge rampa başlarından hesaplanır:

$ "HIGH/LOW düz bölgesi" = X_"line" - T_r = P_"line" - 0.9 T_r - 0.1 T_f, quad quad "NULL düz bölgesi" = N_"line" - 0.9 T_f - 0.1 T_r $ <eq:txduz>

HS MIN köşesinde HIGH/LOW düz bölgesi $4.84825 - (0.9 dot 2.5 + 0.1 dot 2.5) = 2.348$ µs, LS MIN köşesinde 21.10 µs'dir; sinyal tam genliğe ulaşıp yeniden 0 V'a döner. Varsayılan HS profilinde bütün verici kontrolleri sağlanır: FPGA VOH (2.4 V) ≥ hat sürücü VIH (2.31 V) ve FPGA VOL (0.4 V) ≤ hat sürücü VIL (0.99 V); gerçek bit hızı sapması %0.005; hattaki $Y$ (9.9995–10.0005 µs) ve $X_"line"$ (4.848–5.152 µs) ARINC-429 sınırları içinde; boşluk 39.998 µs ≥ 4 · 9.75 µs; hat sürücü eğimleri ve $V_"DIFF"$ (9–11 V) ARINC-429 sınırları içindedir.

// ================================================================== 6 SENARYO
= Test senaryoları ve hata yeri tespiti <sec:senaryo>

== Senaryo oluşturma süreci

Bir test senaryosu @fig:akis'teki altı adımda oluşturulur ve yürütülür: bileşen profilleri ve test parametreleri seçilir; sınırlar hesaplanır ve tutarlılık kontrolleri geçilir; yazmaç değerleri oluşturulur; değerler IP çekirdeğine yüklenir ve geri okunarak doğrulanır; senaryo seçilen ortamda yürütülür; kayıtlar analiz edilir. Sonuçlar, bileşen, sınır veya test amacı değiştirilerek senaryonun iyileştirilmesinde kullanılır.

== Senaryo parametrelerinin etkisi

@tab:senaryo, referans çalışma noktasından tek bir parametre değiştirildiğinde alıcı yazmaç değerlerinin nasıl değiştiğini gösterir. Sistem saatinin iki katına çıkarılması bütün sınırları saat çevrimi cinsinden yaklaşık iki katına çıkarır; test toleransı sınırları simetrik olarak daraltır veya genişletir; ½ bit süresi referansının değiştirilmesi yalnız HIGH/LOW süresi sınırlarını etkiler; hız profilinin değişmesi ise sınırları tümüyle yeniden belirler. Saat toleransının ±50 ppm'den ±200 ppm'e çıkarılması ve FPGA giriş standardının değiştirilmesi, 50 MHz'de bir saat çevriminden küçük etki yaptığından yazmaç değerlerini değiştirmemektedir.

#figure(
  table(
    columns: (1fr, auto, auto, auto, auto, auto, auto),
    align: (left, right, right, right, right, right, right),
    toprule,
    table.header([*Senaryo*], [*f (MHz)*], [*min P*], [*max P*], [*min B*], [*max B*], [*Filtre*]),
    midrule,
    ..D.scenarios.map(r => (
      r.name, str(r.clk), str(r.min_pulse), str(r.max_pulse), str(r.min_bit), str(r.max_bit), str(r.gf),
    )).flatten(),
    botrule,
  ),
  caption: [Senaryo parametrelerinin alıcı yazmaç değerlerine etkisi (clk). P: HIGH/LOW süresi, B: bit süresi. Bütün satırlarda tutarlılık kontrolleri sağlanmaktadır.],
) <tab:senaryo>

== Örnek senaryo tanımları

@tab:ornek, platformla yürütülebilen tipik senaryoları yapılandırma, uyarım ve beklenen sonuç ile birlikte tanımlar. Sınır senaryolarındaki beklenen sonuçlar, çözücünün sınır değerlerini tam değerinde kabul edip bir saat çevrimi dışında reddetmesine dayanır (@sec:cozucu); donanımda hat sürücü ve hat alıcı gecikmeleri nedeniyle bit diyagnostik ile ölçülen süreler esas alınır.

#block(breakable: false)[
#figure(
  table(
    columns: (auto, 1fr, 1fr, 1fr),
    align: (left, left, left, left),
    toprule,
    table.header([*Senaryo*], [*Yapılandırma*], [*Uyarım*], [*Beklenen sonuç*]),
    midrule,
    [Kabul], [Hesaplanan kullanıcı tanımlı sınırlar], [Nominal verici (250/250 clk), veri desenleri], [Bütün paketler kabul; hata kaydı yok],
    [HIGH/LOW alt sınırı], [`min_pulse` = 81], [`PULSE_DUR` = 81 ve 80 clk], [81: kabul; 80: `PULSE_GLITCH`],
    [HIGH/LOW üst sınırı], [`max_pulse` = 408], [`PULSE_DUR` = 408 ve 409 clk], [408: kabul; 409: `PULSE_STUCK`],
    [Bit süresi alt sınırı], [`min_bit` = 463], [HIGH/LOW + NULL = 463 ve 462 clk], [463: kabul; 462: `BIT_EARLY`],
    [Boşluk ihlali], [Standart], [Paketler arası 2 bit boşluk], [`GAP_VIOLATION`; standart boşlukta alım sürer],
    [Parity], [Tek (odd) Parity], [Çift (even) Parity'li paket], [`PARITY`; paket reddedilir],
    [Hız uyuşmazlığı], [Alıcı LS], [Verici HS (veya tersi)], [Paket kabul edilmez; `PULSE_GLITCH` / `PULSE_STUCK`],
    [Hat polaritesi], [Standart], [Hat zorlama HIGH / LOW / NULL], [Alıcı durumu `10` / `01` / `00`; A/B ters bağlantı tespiti],
    [Verici geri okuma], [TX BIT ve karşılaştırıcı etkin], [Sürekli gönderim], [Bütün paketler eşleşir; `WORD_MISMATCH` yok],
    botrule,
  ),
  caption: [Örnek senaryo tanımları (HS, 50 MHz).],
) <tab:ornek>
]

== Geri döngü testleri <sec:loop>

Geri döngü testinde kartın verici çıkışı, test edilecek alıcı girişlerine bağlanır; verici geri okuma kanalı da verici hattını kart üzerindeki kendi hat alıcısıyla dinler (@fig:s-loop). Test kümesi IP çekirdeğinin bütün işlevlerini tek kart üzerinde kapsar (@tab:loop). Sonuçlar test, kontrol ve ölçüm düzeyinde listelenir ve metin ya da JSON raporu olarak kaydedilir.

#figure(
  table(
    columns: (auto, 1fr),
    align: (left, left),
    toprule,
    table.header([*Test*], [*Doğrulanan özellik*]),
    midrule,
    [Bağlantı ve kimlik, hazırlık], [IP çekirdeği kimliği, sürümü, yetenekleri, saat frekansı; reset, kayıt birimi ve karşılaştırıcı hazırlığı],
    [Hat boşta seviyesi], [Boştayken bütün alıcıların NULL (`00`) görmesi; ters bağlı alıcı çıkışının tespiti],
    [Hat polaritesi], [Hat zorlama HIGH / LOW / NULL ile alıcı durumları; A/B ters bağlantı, kopuk kablo, ters alıcı çıkışı],
    [Tek veri paketi (HS / LS)], [Paket oluşturucu ve Parity; verici, geri okuma ve alıcı sayaçları, son paket, karşılaştırıcı],
    [Veri bütünlüğü (HS / LS)], [Desen paketlerinin sırasının ve içeriğinin birebir alınması],
    [Bit zamanlaması (HS / LS)], [Bit diyagnostik ile ölçülen HIGH/LOW, NULL ve bit sürelerinin kabul aralığında olması; hat sürücü + hat alıcı asimetrisi; hat gürültüsü],
    [Periyot ve boşluk ölçümü (HS / LS)], [Zaman damgası farklarıyla zamanlayıcı periyodunun ve paketler arası boşluğun saat çevrimi doğruluğunda ölçülmesi],
    [Art arda gönderim (HS / LS)], [En kısa boşlukla kesintisiz akışta kayıpsız ve hatasız alım],
    [HS ↔ LS geçişi], [Ardışık hız değişimlerinde alımın sürmesi],
    [Hız uyuşmazlığı tespiti], [Uyumsuz hızda paketin reddedilmesi ve doğru hata bayrağı],
    [Parity hatası tespiti], [Çift Parity'li paketin reddedilmesi ve hata kaydı],
    [Boşluk ihlali tespiti], [2 bit boşlukta `GAP_VIOLATION`; standart boşluğa dönüşte alımın sürmesi],
    [Kayıt birimi kontrolleri], [`ENABLE = 0`, `FREEZE` ve `GLOBAL_FREEZE` davranışı, `DROP_CNT`],
    [Kullanıcı tanımlı yapılandırma], [Hesaplanan verici/alıcı yapılandırmasıyla desen ve bit zamanlaması],
    botrule,
  ),
  caption: [Geri döngü test kümesi.],
) <tab:loop>

#figure(
  shot("s27_test_loopback"),
  caption: [Test sekmesi, geri döngü modu: kanal ve hız seçimi, test listesi ve sonuç tablosu.],
) <fig:s-loop>

== Bağımsız referans cihazla doğrulama <sec:ballard>

Geri döngü testinde verici ve alıcı aynı kart üzerinde ve aynı saatle çalışır; bu nedenle vericinin ve alıcının aynı yönde hatalı olduğu bir durum geri döngüde fark edilmeyebilir. Uygulama bu yüzden Ballard BusBox / OmniBusBox gibi bağımsız bir ARINC-429 referans cihazıyla doğrulama modunu da destekler (@fig:s-ballard). Bu modda verici yolu (kart → referans cihaz) ve alıcı yolu (referans cihaz → kart) ayrı ayrı test edilir; böylece hatanın verici tarafında mı, alıcı tarafında mı olduğu ayrıştırılır.

- Kart vericisi → referans alıcısı: tek paket ve bit/Label sırası, veri bütünlüğü deseni, zamanlayıcı periyodunun referans cihazın zaman damgasıyla bağımsız olarak doğrulanması, en kısa boşlukla art arda gönderim, Parity hatası üretimi ve HS ↔ LS geçişi.
- Referans vericisi → kart alıcısı: tek paket ve bit/Label sırası, veri bütünlüğü deseni, hat alıcı zincirinin referans sinyale göre HIGH/LOW süresi sapmasının ölçülmesi, art arda alım, Parity hatası enjeksiyonu, hız uyuşmazlığı ve HS ↔ LS geçişi.
- Çift yönlü yük testi: her iki yönün eşzamanlı olarak doğrulanması.

#figure(
  shot("s28_test_ballard"),
  caption: [Test sekmesi, referans cihazla doğrulama modu.],
) <fig:s-ballard>

== Otonom periyodik test <sec:pcs>

Otonom modda seçilen testler, IP çekirdeğinin yanında bulunan bir komut sıralayıcının (AXIL Studio PCS) program belleğine bir kez yüklenir ve FPGA içinde periyodik olarak çalışır (@fig:s-pcs). Bilgisayardan IP çekirdeğine test komutu gönderilmez. Bilgisayar sonradan bağlandığında yalnızca komut sıralayıcının belleğindeki sayaçlar okunur: tamamlanan ve başarılı tur sayısı, test ve kanal bazında hata sayaçları, en yüksek hat gürültüsü ve ilk hatanın ayrıntıları (tur, test, kanal, neden, beklenen ve okunan değer). On beş testten oluşan küme; IP çekirdeği kimliğini, hat boşta seviyesini ve polaritesini, HS ve LS tek paket ve veri bütünlüğünü, en kısa boşlukla art arda gönderimi, hız geçişini, Parity hatası, hız uyuşmazlığı ve boşluk ihlali tespitini, bit zamanlaması ile hat gürültüsünü ve kayıt birimi kontrollerini kapsar. Bu mod, dayanıklılık ve sistem entegrasyonu testlerinde arayüzün uzun süreler boyunca izlenmesini sağlar.

#figure(
  shot("s29_test_pcs"),
  caption: [Test sekmesi, otonom periyodik test modu: test kümesi, tur ayarları ve sayaç görünümü.],
) <fig:s-pcs>

== Hata yeri tespiti <sec:hatayeri>

Platformun hatayı yalnızca tespit etmekle kalmayıp kaynağını da belirleyebilmesi, birkaç bilginin birlikte kullanılmasına dayanır:

- Hata bayrağı ve bit numarası: Hatanın türü ve veri paketinin hangi bitinde oluştuğu (@tab:hata, @tab:kayit).
- Zaman damgası: Hatanın ne zaman oluştuğu ve önceki olaylarla ilişkisi; 50 MHz'de 20 ns çözünürlük.
- Bit diyagnostik: Hatalı bitin ve komşu bitlerin HIGH/LOW, NULL ve anlık bozulma süreleri.
- Kanal ve yol ayrımı: Hangi alıcı kanalında oluştuğu; referans cihazla verici ve alıcı yollarının ayrı ayrı sınanması; verici geri okuma kanalının sonucu.
- IP çekirdeği durumu: Hattın sürekli geçersiz durumda kalması, sinyal olmaması ve kayıt biriminin durumu (@fig:s-ip).

@tab:hatayeri, tipik belirtiler için bu bilgilerden çıkarılan olası hata kaynaklarını özetler. Çıkarımlar olasılık belirtir; uygulama başarısız kontrollerde benzer olası nedenleri raporlar.

#figure(
  table(
    columns: (1fr, 1fr, 1fr),
    align: (left, left, left),
    toprule,
    table.header([*Belirti*], [*Kullanılan bilgi*], [*Olası kaynak*]),
    midrule,
    [Referans cihazla verici yolunda hata, alıcı yolunda hata yok], [Yol ayrımı], [Verici zinciri: FPGA verici tasarımı veya hat sürücü],
    [Referans cihazla alıcı yolunda hata, verici yolunda hata yok], [Yol ayrımı, bit diyagnostik], [Alıcı zinciri: hat alıcı entegresi veya FPGA alıcı ayarları],
    [Verici geri okumada `WORD_MISMATCH` veya `NO_ECHO`], [Karşılaştırıcı bayrakları, sayaçlar], [Verici zinciri veya verici hattı],
    [Hat sürekli `11`, `BUS_FAULT`], [IP çekirdeği durumu, hata bayrağı], [Hat alıcı çıkışının ters bağlanması veya besleme eksikliği],
    [Bütün bitler ters alınıyor], [Veri paketi içeriği], [A/B hattının ters bağlanması],
    [Hatta hiç sinyal yok], [IP çekirdeği durumu, sayaçlar], [Kopuk kablo veya kapalı verici],
    [Belirli bitlerde `PULSE_GLITCH` veya `BIT_EARLY`, kısalmış HIGH/LOW süresi], [Bit numarası, bit diyagnostik], [Hat sürücü eğimi, hat yükü veya eşik sorunu],
    [`NOISE_VIOLATION`, yüksek anlık bozulma süreleri], [Bit diyagnostik, boşluk bozulması], [Hat gürültüsü veya kablolama],
    [Zamanlama temiz, yalnız `PARITY` hatası], [Hata bayrağı, veri paketi], [Veri kaynağı veya verici yazılımı],
    botrule,
  ),
  caption: [Belirtilere göre olası hata kaynakları.],
) <tab:hatayeri>

// ================================================================== 7 SONUÇLAR
= Sonuçlar, doğrulama ve sınırlar <sec:sonuc>

== Sonuçlar ve verici–alıcı uyumu

@tab:register, 50 MHz için hesaplanan alıcı yazmaç değerlerini üç profil için özetler. HS ve LS 12.5 kbps değerleri `a429_presets_pkg.vhd` ve `arinc429_ip.vhd` içindeki donanım ön ayarlarıyla aynıdır; tablo doğrudan hesap sonuçlarından üretilmiştir.

#let regrow(name, key) = (name, ..("HS", "LS", "LSW").map(p => [#D.at(p).rx_vars.at(key)]))
#figure(
  table(
    columns: (1fr, auto, auto, auto),
    align: (left, right, right, right),
    toprule,
    table.header([*Yazmaç / sınır (clk)*], [*HS*], [*LS 12.5k*], [*LS 12–14.5k*]),
    midrule,
    ..regrow([`min_pulse` (en kısa HIGH/LOW)], "min_pulse"),
    ..regrow([`max_pulse` (en uzun HIGH/LOW)], "max_pulse"),
    ..regrow([`min_bit` (en kısa bit)], "min_bit"),
    ..regrow([`max_bit` (en uzun bit)], "max_bit"),
    ..regrow([`glitch_filter_size` (bozulma filtresi)], "glitch_filter_size"),
    ..regrow([`max_pulse_err` (HIGH/LOW bozulma tol.)], "max_pulse_glitch_error"),
    ..regrow([`max_null_err` (NULL bozulma tol.)], "max_null_glitch_error"),
    ..regrow([`max_gap_err` (boşluk bozulma tol.)], "max_gap_glitch_error"),
    midrule,
    ..regrow([Boşluk eşiği, $4 C_"minB"$], "word_gap_base"),
    ..regrow([En kısa NULL (türetilmiş)], "min_null"),
    ..regrow([En uzun NULL (türetilmiş)], "max_null"),
    botrule,
  ),
  caption: [Alıcı yazmaç değerleri (50 MHz, ±50 ppm, $epsilon = 0.05$, HI-8591, LVCMOS33).],
) <tab:register>

Vericinin ürettiği nominal değerler (HS: HIGH/LOW 250, bit 500 clk) alıcı sınırları içindedir: $81 <= 250 <= 408$ ve $463 <= 500 <= 539$. @eq:nullsinir'e göre 250 clk'lik bir HIGH/LOW süresi için kabul edilen NULL aralığı $463 - 250 = 213$ ile $539 - 250 = 289$ clk arasıdır ve vericinin ürettiği 250 clk'lik NULL bu aralıktadır (@fig:pn'deki üçgen işaret). Bu nedenle geri döngü testi en kötü köşelerde de sınırların dışına çıkmaz.

== Doğrulama <sec:dogrulama>

Platformun ve raporun doğruluğu dört yoldan sağlanmıştır:

+ Hesap ile tutarlılık. Şekiller, sayısal tablolar ve @tab:register, uygulamanın hesap yönteminden; ekran görüntüleri uygulamanın kendisinden otomatik olarak üretilir.
+ Elle yeniden hesaplama. @tab:esik-hs, @tab:gecikme, @tab:pulse, @tab:clk ve @tab:tx'teki ara adımlar elle hesaplanmış ve uygulamanın sonuçlarıyla karşılaştırılmıştır.
+ Donanım ile tutarlılık. 50 MHz ön ayarları yeniden hesaplanmış ve VHDL sabitleriyle birebir aynı bulunmuştur.
+ Test paketleri. IP çekirdeği 20 VHDL testi, AXI4-Lite arayüz testi, sentezlenmiş devre üzerinde geri döngü testi ve 13 biçimsel ispatla; uygulama 53 otomatik testle doğrulanmıştır. Uygulamanın geri döngü test kümesi, geliştirme sırasında IP çekirdeğinin RTL modeline karşı da çalıştırılmıştır.

== Sınırlar <sec:sinirlar>

=== Baskın etki

HS'te $|E_r| + |E_f|$ 3 µs'yi aşarken hat alıcı gecikmesi yaklaşık 1 µs'dir. $P_"min"$'in küçük çıkmasının (1.72 µs) nedeni, en zayıf geçerli genliğin (6.5 V), en yüksek eşiğin (6.5 V) ve en yavaş eğimin (2 µs) aynı anda seçilmesidir; bu birleşim fiziksel olarak mümkün olduğundan sınırlar bu köşeyi kapsamak zorundadır.

=== Kablo ve kenar biçimi

Kablo etkisi ayrıca modellenmez (V3) ve kenarlar doğrusal kabul edilir (V1).

=== Verici köşe eşleşmesi

$X_"line"$ hesabında $T_r$ ve $T_f$'nin aynı köşeden geldiği varsayılır. Yükselen ve düşen eğimlerin bağımsız uçlarda olabileceği bir hat sürücü için $X_"line"$ aralığı $±0.1 |T_(r,"MAX") - T_(f,"MIN")|$ kadar genişler; HI-8597 HS profilinde bu durumda en kısa $X_"line"$ 4.72 µs olur ve 4.75 µs alt sınırının altına düşer.

=== Referans cihaz ölçüm çözünürlüğü

Referans cihazın zaman damgası 1 µs çözünürlüktedir; bu nedenle referans cihazla yapılan periyot doğrulaması, saat frekansı ayarındaki hatalar gibi büyük sapmaları yakalar, ancak ppm mertebesindeki saat kaymasını ölçemez.

=== Hata yeri tespitinin kesinliği

@tab:hatayeri'deki çıkarımlar olasılık belirtir; kesin sonuç için şüpheli bileşenin ölçüm cihazıyla ayrıca incelenmesi gerekebilir.

=== Doğrulanmamış profiller

HI-8585, HI-8592 ve HS-3182 hat sürücü profilleri bu çalışmada datasheet'lerle doğrulanmamıştır.

// ================================================================== 8 DEĞERLENDİRME
= Genel değerlendirme <sec:degerlendirme>

Bu raporda, ARINC-429 arayüzlerinin test ve doğrulaması için yapılandırılabilir bir FPGA IP çekirdeği ile bu çekirdeği yapılandıran, test senaryolarını yürüten ve sonuçları analiz eden #app-full sunulmuştur.

FPGA'nın hattı doğrudan değil hat alıcı entegresi üzerinden gözlemlemesi nedeniyle, ölçülen bit sürelerinin standart değerlerden entegreye bağlı ve küçük olmayan ölçüde farklılaştığı gösterilmiştir. Bu farkı en kötü durum koşullarında sınırlayan zamanlama analizi kaynaklarıyla birlikte verilmiş; sonuçlar yazmaç değerlerine kadar izlenebilir biçimde hesaplanmış ve donanım ön ayarlarıyla birebir doğrulanmıştır.

IP çekirdeği hesaplanan sınırları çalışma sırasında uygular; hataları sekiz fiziksel ve üç doğrulama hata bayrağıyla türüne ve oluştuğu bite göre sınıflandırır, kayıtları 64 bit zaman damgasıyla saklar, bit diyagnostik birimiyle her bitin sürelerini ölçer ve verici kanalıyla bilerek hatalı sinyal üretebilir. Uygulama ise entegre profillerinden kabul sınırlarını hesaplar, IP çekirdeğine yükler, test senaryolarını geri döngü, bağımsız referans cihaz ve otonom periyodik test ortamlarında yürütür ve kayıtlardan hatanın yerini ve olası nedenini çıkarır.

Böylece standarda uygun sinyallerin hatalı olarak reddedilmesi ve hatalı sinyallerin gözden kaçması önlenir, hatanın yeri kanal ve bit düzeyinde belirlenir, entegre değişikliği yalnızca ilgili profilin güncellenmesini gerektirir ve test sonuçları zaman damgalı kayıtlarla izlenebilir ve tekrarlanabilir hale gelir.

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

#show figure.where(kind: table): set block(breakable: true)

= Değerlerin kaynak durumu <ek:kaynak>

#figure(
  table(
    columns: (1fr, auto),
    align: (left, left),
    toprule,
    table.header([*Değer*], [*Durum*]),
    midrule,
    [Bit hızları, seviyeler, 4 bit boşluk, RZ kodlama], [Kaynakla doğrulandı @aim-api @aim-tutorial],
    [$Y$ ± %2.5, $X$ ± %5, yükselme/düşme 1.5 ± 0.5 ve 10 ± 5 µs], [Kaynakla doğrulandı @aim-tutorial],
    [$X$ ve $Y$ ölçüm referansı (rampa başından rampa başına)], [Kaynakla doğrulandı (@tab:koordinat)],
    [HI-8591: $V_(1,"MAX")$ 6.5 V, $V_(N,"MIN")$ 2.5 V, nominal 6.0 / 3.3 V, $t_P$ 600 / 1000 ns, $t_"rr"$ 15 / 50 ns], [Datasheet @hi8591],
    [HI-8591: $V_(1,"MIN")$ 5.5 V, $V_(N,"MAX")$ 4.0 V], [Varsayım],
    [HI-8591: $t_P$ ve $t_"rr"$ MIN = 0], [Fiziksel alt sınır],
    [HI-8591 $t_P$'nin "eşik anı → çıkış %50" yorumu], [Yorum],
    [HI-8597: $V_"IL"$/$V_"IH"$, $V_"DIFF"$ 9–11 V, eğimler, $t_P$ 500 ns tipik], [Datasheet @hi8597],
    [HI-8597: $t_P$ MIN 200 / MAX 1000 ns, asimetri ±150 ns, $T_r$–$T_f$ köşe eşleşmesi], [Varsayım],
    [LVCMOS33 eşikleri; FPGA kenarı 3 ns], [Standart @jesd8c; kenar süresi varsayım],
    [$epsilon = 0.05$, bozulma oranları, ±50 ppm], [Tasarım / test tercihi],
    botrule,
  ),
  caption: [Kullanılan değerlerin kaynak durumu.],
) <tab:kaynak-durum>

= Tam sayısal sonuçlar <ek:sayisal>

Aşağıdaki tablolar `data/sonuclar.json` dosyasından derleme sırasında üretilir. Satır adları uygulamanın Config sekmesindeki adlarla aynıdır; böylece rapordaki bir değer uygulamada doğrudan bulunabilir.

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
  rows-table(p, "rx_rows", [Alıcı ara sonuçları, #nm.])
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
    caption: [Alıcı süre sınırları, #nm.],
  )
  rows-table(p, "tx_rows", [Verici değerleri, #nm. Saat çevrimleri: HIGH/LOW #d.tx_clk.pulse, NULL #d.tx_clk.null, bit #d.tx_clk.bit, boşluk #d.tx_clk.gap clk.])
}

= Revizyon geçmişi ve yeniden üretim <ek:rev>

#figure(
  table(
    columns: (auto, auto, 1fr),
    align: (left, left, left),
    toprule,
    table.header([*Rev.*], [*Commit*], [*Değişiklik*]),
    midrule,
    [1], [`899397c`], [İlk sürüm: elektriksel hesap dokümanı.],
    [2], [`c917cfe`], [Alıcı $X$ referansı hatalı olarak geçişlerin %10 noktalarına alındı.],
    [3], [`430e282`], [@aim-tutorial s. 12 şekli vektör koordinatlarıyla yeniden incelendi; $X$ ve $Y$ rampa başlarından ölçülecek biçimde düzeltildi; 50 MHz ön ayarları yeniden hesaplandı.],
    [4], [`9f524e9`], [Rapor Typst ile yeniden dizildi; şekiller vektör olarak üretildi.],
    [5], [`5d4883a`], [Rapor IP çekirdeği, uygulama ve test senaryolarını kapsayacak biçimde genişletildi; ekran görüntüleri eklendi.],
    [6], [—], [Başlık, özet ve terimler güncellendi: Türkçe terim kuralı uygulandı, uygulama adı "#app-full" oldu, hata yeri tespiti bölümü ve sayaçlar/zaman damgası bölümü eklendi, bölüm yapısı yeniden düzenlendi.],
    botrule,
  ),
  caption: [Revizyon geçmişi.],
) <tab:rev>

Rapor, şekiller, sayısal veri ve ekran görüntüleri şu komutla yeniden üretilir (Typst derleyicisi `pip install -r tools/elec_doc/requirements.txt` ile kurulur; ekran görüntüleri için PySide6 gerekir):

```
py tools/elec_doc/build_doc.py --shots
```
