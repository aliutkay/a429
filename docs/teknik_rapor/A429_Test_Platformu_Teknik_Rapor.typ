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
  pagebreak(weak: true)
  v(0.4em)
  set text(15pt, weight: "bold")
  block(below: 0.9em, it)
}
#show heading.where(level: 2): it => {
  v(0.7em)
  set text(12pt, weight: "bold")
  block(below: 0.55em, it)
}
#show heading.where(level: 3): it => {
  v(0.45em)
  set text(10.5pt, weight: "bold")
  block(below: 0.45em, it)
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
  ARINC-429, sivil ve askerî havacılık sistemlerinde ekipmanlar arası sayısal veri aktarımı için yaygın biçimde kullanılan bir haberleşme standardıdır. Bu arayüzlerin güvenilir biçimde doğrulanması iki temel gereksinimi birlikte karşılamayı zorunlu kılar: standarda aykırı sinyallerin yüksek doğrulukla yakalanması ve tespit edilen arızanın kaynağının (hat sürücü entegresi, hat alıcı entegresi, FPGA tasarımı veya kablolama) ayrıştırılabilmesi. Ancak FPGA, hattaki analog dalga formunu doğrudan değil, hat alıcı entegresinin sayısal çıkışı üzerinden gözlemlemektedir. Alıcı karar eşikleri, kenar eğimleri, yayılım gecikmeleri ve saat çözünürlüğü nedeniyle FPGA girişinde ölçülen bit zamanlaması standart değerlerden belirgin biçimde sapar; bu nedenle yalnızca nominal standart sınırlarına dayanan test düzenekleri geçerli sinyalleri hatalı biçimde reddedebilir veya hatalı sinyalleri gözden kaçırabilir.

  Bu çalışmada, söz konusu ölçüm düzlemi farkını analitik olarak modelleyen ve hata kaynağını kanal ile bit düzeyinde ayrıştırabilen bir doğrulama platformu geliştirilmiştir. Platform; üreticiden bağımsız, yapılandırılabilir bir FPGA IP çekirdeği ile #app-full bileşenlerinden oluşmaktadır. IP çekirdeği çok kanallı alıcı (RX), verici (TX) ve verici geri okuma (TX BIT) birimlerini içerir; çalışma anında güncellenebilen kabul sınırlarıyla bit zamanlamasını saat çevrimi çözünürlüğünde (50 MHz'de 20 ns) denetler, hataları sekiz fiziksel ve üç doğrulama bayrağıyla sınıflandırır, her bitin darbe, NULL ve anlık bozulma (glitch) sürelerini ölçer ve kontrollü hata enjeksiyonu gerçekleştirir. Analiz uygulaması ise bileşen profillerinden en kötü durum zamanlama zarfını hesaplayarak donanım yazmaç değerlerini otomatik biçimde üretir, kayıtları beş ayrı görünümde inceler ve başarısız kontroller için olası arıza nedenlerini raporlar.

  Geliştirilen platform; geri döngü, bağımsız referans cihazı ile ayrıştırılmış yol testi ve FPGA içinde bilgisayardan bağımsız çalışan otonom periyodik test olmak üzere üç doğrulama ortamını desteklemektedir. Analitik zamanlama modeli, elle yapılan ara hesaplamalar ve VHDL donanım ön ayarlarıyla birebir doğrulanmıştır. Sonuç olarak, farklı entegre profillerine hızla uyarlanabilen, izlenebilir ve tekrarlanabilir bir ARINC-429 test ve doğrulama altyapısı ortaya konulmuştur.

  #v(0.3em)
  *Anahtar kelimeler:* ARINC-429, FPGA IP çekirdeği, test ve doğrulama, zamanlama analizi, hata kaynağı tespiti, bit diyagnostik, hata enjeksiyonu.
]

#pagebreak()
#[
  #set text(10pt)
  #set par(leading: 0.55em, spacing: 0.7em)
  #outline(title: [İçindekiler], indent: 1.2em, depth: 2)
]

// ================================================================== SEMBOLLER
#pagebreak()
#heading(numbering: none)[Semboller]

#show figure.where(kind: table): set block(breakable: true)
#figure(
  table(
    columns: (auto, 1fr, auto),
    align: (left, left, center),
    toprule,
    table.header([*Sembol*], [*Tanım*], [*Birim*]),
    midrule,
    table.cell(colspan: 3)[*ARINC-429 profili*],
    $R_"MIN", R_"NOM", R_"MAX"$, [Profilin en düşük, nominal ve en yüksek bit hızı], [kbps],
    $Y = T_"bit"$, [Bit süresi: yükselen rampa başlangıcından sonraki bitin rampa başlangıcına], [µs],
    $X = T_(1\/2)$, [½ bit süresi: yükselen rampa başlangıcından düşen rampa başlangıcına (aktif HIGH/LOW darbe bölümü)], [µs],
    $delta_"bit", delta_(1\/2)$, [$Y$ ve $X$ bağıl toleransları (0.025 ve 0.05)], [—],
    $t_r, t_f$, [Yükselme ve düşme süreleri (%10–%90 genlik aralığı)], [µs],
    $T_r, T_f$, [Tam rampa süreleri (%0–%100 genlik aralığı), $T = t\/k$], [µs],
    $k$, [%10–%90 aralığının tam rampaya oranı (0.8)], [—],
    $A$, [Hat alıcı girişindeki diferansiyel genlik], [V],
    table.cell(colspan: 3)[*Hat alıcı (HI-8591) ve FPGA*],
    $V_1, V_N$, [Veri (ONE/ZERO) ve NULL karar eşikleri], [V],
    $c_r, c_f$, [$X$ başlangıç ve bitiş noktalarının rampa üzerindeki göreli konumu], [—],
    $E_r, E_f$, [Yükselen ve düşen kenar eşik sapmaları], [µs],
    $t_"PLH", t_"PHL"$, [Hat alıcı yayılım gecikmeleri], [ns],
    $t_"rr", t_"fr"$, [Hat alıcı çıkışının %10–%90 geçiş süreleri], [ns],
    $v$, [FPGA giriş eşiğinin hat alıcı çıkış salınımına oranı], [—],
    $G_r, G_f$, [Eşik geçiş anından FPGA algılama anına kadar kenar gecikmesi fonksiyonu], [ns],
    $D_r, D_f$, [İlgili uç durumdaki kenar gecikmeleri], [µs],
    $P$, [FPGA girişinde ölçülen aktif darbe (HIGH/LOW) süresi], [µs],
    $N$, [FPGA girişinde ölçülen NULL süresi], [µs],
    $B$, [FPGA girişinde ölçülen bit süresi], [µs],
    table.cell(colspan: 3)[*Saat ve sayaç*],
    $f, f_"lo", f_"hi"$, [Sistem saat frekansı ve ±ppm toleranslı alt/üst uçları], [MHz],
    $epsilon$, [Test toleransı (güvenlik payı)], [—],
    $C$, [Saat çevrimi cinsinden kabul sınırı], [clk],
    table.cell(colspan: 3)[*Hat sürücü (HI-8597)*],
    $P_"FPGA"$, [FPGA'nın ürettiği aktif darbe (HIGH/LOW) süresi], [µs],
    $Delta_"thr", Delta_"drv"$, [FPGA → hat sürücü eşik kayması ve hat sürücü gecikme asimetrisi], [µs],
    $P_"line"$, [Hattaki darbe süresi, %10 → %10 geçiş noktaları arası (HI-8597 tanımı)], [µs],
    $X_"line"$, [Hattaki ½ bit süresi (ARINC-429 standart tanımı)], [µs],
    botrule,
  ),
  caption: [Çalışmada kullanılan semboller ve birimleri. MIN, NOM ve MAX alt indisleri sırasıyla en küçük, nominal ve en büyük değerleri ifade etmektedir.],
  kind: table,
) <tab:semboller>
#show figure.where(kind: table): set block(breakable: false)

// ================================================================== 1 GİRİŞ (gövde: arap rakamlı sayfa numaraları)
#pagebreak()
#set page(numbering: "1", header: body-header, footer: page-footer)
#counter(page).update(1)
= Giriş <sec:giris>

ARINC-429, sivil ve askerî havacılık elektroniği (aviyonik) sistemlerinde alt birimler arasında güvenilir sayısal veri aktarımı sağlamak üzere tanımlanmış temel bir haberleşme standardıdır @arinc429. Fiziksel katmanda veri; ±10 V nominal diferansiyel genliğe, kontrollü kenar eğimlerine ve üç kararlı seviyeye (HIGH, NULL, LOW) sahip bir dalga formuyla iletilir. Standart, bu dalga formunun zamanlama parametrelerini belirli toleranslar dahilinde sınırlandırmaktadır; örneğin yüksek hız (100 kbps) modunda ½ bit süresi $5" µs" plus.minus %5$, toplam bit süresi ise $10" µs" plus.minus %2.5$ olarak belirlenmiştir @aim-tutorial.

Aviyonik ekipmanların doğrulama süreçlerinde ARINC-429 arayüzlerinin test edilmesi, yalnızca veri içeriğinin kontrolüyle sınırlı kalmamakta; standarda aykırı fiziksel sinyallerin kesin biçimde ayırt edilmesini ve saptanan bir hatanın hangi donanım ya da yazılım bileşeninden kaynaklandığının ortaya çıkarılmasını gerektirmektedir. Bu çalışma, söz konusu gereksinimleri karşılamak üzere geliştirilen yapılandırılabilir bir FPGA IP çekirdeğini, analitik zamanlama modelini ve #app-full yazılımını kapsamlı biçimde sunmaktadır.

== Problem tanımı

ARINC-429 arayüzlerinin donanım düzeyinde doğrulanmasında uygulamada dört temel teknik güçlükle karşılaşılmaktadır:

*Ölçüm düzlemi farkı.* ARINC-429 zamanlama sınırları doğrudan diferansiyel hat üzerinde tanımlanmıştır. Buna karşın FPGA, hattaki analog dalga formunu değil, hat alıcı entegresinin sayısal çıkışını gözlemler. İki gözlem düzlemi arasında dört fiziksel etken nedeniyle önemli farklar oluşur: eğimli hat kenarlarının alıcı karar eşiklerini kesme anları, hat alıcı entegresinin yayılım gecikmeleri, FPGA giriş eşiğinin alıcı çıkış geçişi üzerindeki göreli konumu ile sistem saatinin çözünürlük ve frekans toleransı. Bu etkilerin kümülatif sonucu ihmal edilemeyecek düzeydedir: yüksek hızda hatta $4.75$–$5.25$ µs aralığında olan ½ bit süresi FPGA girişinde $1.72$–$7.76$ µs aralığına, düşük hızda $38$–$42$ µs olan aralık ise $20.6$–$55.5$ µs aralığına genişleyebilmektedir (@sec:zaman). Dolayısıyla sınırları yalnızca standart değerlerine göre ayarlanan bir test düzeneği geçerli sinyalleri hatalı biçimde reddederken, deneme yanılmayla gevşetilen sınırlar standart dışı sinyallerin gözden kaçmasına yol açar.

*Kabul sınırlarının bileşen bağımlılığı.* Geçerli zamanlama sınırları; kullanılan hat alıcı entegresinin karar eşiklerine, yayılım gecikmelerine ve çıkış geçiş sürelerine, FPGA giriş/çıkış standardına, saat frekansına ve verici tarafında hat sürücünün eğim karakteristiklerine doğrudan bağlıdır. Tasarımda bu bileşenlerden herhangi biri değiştiğinde sınırların yeniden hesaplanması gerekir. Çok sayıda en kötü durum kombinasyonu, yuvarlama yönü ve ölçüm referansı içeren bu hesabın elle yapılması hem zaman alıcı hem de hataya açıktır.

*Hata kaynağının ayrıştırılamaması.* Yalnızca geçti/kaldı sonucu üreten geleneksel test yöntemleri; arızanın hangi kanalda, veri paketinin hangi bitinde ve hangi anda gerçekleştiğini ortaya koyamaz. Bu ayrıntıların eksikliğinde, hatanın hat sürücüden mi, hat alıcıdan mı, FPGA mantığından mı yoksa kablolamadan mı kaynaklandığını belirlemek güçleşir.

*Doğrulama senaryolarının çeşitliliği.* Kapsamlı bir doğrulama süreci; standarda uygun sinyallerin kabul edildiğini gösteren kabul testlerini, sınırın hemen içinde ve dışında alıcı kararını sınayan sınır testlerini, Parity hatası, boşluk ihlali ve hız uyuşmazlığı gibi durumları kapsayan hata enjeksiyonu testlerini ve uzun süreli dayanıklılık testleri için bilgisayardan bağımsız izleme yeteneğini bir arada gerektirmektedir.

== Önerilen yaklaşım ve temel katkılar

Belirtilen problemlere bütüncül bir çözüm sunmak amacıyla geliştirilen test ve doğrulama platformu, üç ana bileşenin eşgüdümlü çalışması üzerine kurulmuştur (@fig:akis):

- *Analitik zamanlama modeli:* Sinyal zincirindeki her fiziksel elemanın kenar zamanlamasında oluşturduğu sapma ayrı ayrı modellenerek en kötü durum koşullarında birleştirilir ve alıcı ile verici için bileşene özgü zamanlama sınırları elde edilir (@sec:zaman).
- *Yapılandırılabilir FPGA IP çekirdeği:* Hesaplanan sınırları çalışma anında uygular; hataları türüne ve bit konumuna göre zaman damgalı biçimde kaydeder, her bitin darbe, NULL ve anlık bozulma (glitch) sürelerini ölçer ve kontrollü hata enjeksiyonu sağlar (@sec:ip).
- *Analiz ve test uygulaması:* Bileşen veri sayfası profillerinden donanım yazmaç değerlerini otomatik ve izlenebilir biçimde hesaplar, IP çekirdeğini yapılandırır, test senaryolarını üç farklı ortamda yürütür ve elde edilen kayıtlardan olası hata kaynağını raporlar (@sec:app, @sec:senaryo).

#figure(
  image("fig/f11_senaryo_akisi.svg", width: 100%),
  caption: [Geliştirilen platformda test senaryosunun oluşturulması, yürütülmesi ve sonuçlara dayalı yinelemeli iyileştirme akışı.],
) <fig:akis>

Bu çalışmanın başlıca teknik katkıları şu şekilde özetlenebilir:

+ ARINC-429 fiziksel katman ölçüm referanslarının kaynak çizimler üzerinden vektörel olarak doğrulanması ve alıcı/sürücü sinyal zinciri için analitik zamanlama sapması modelinin kurulması.
+ Bileşen profillerini saat çevrimi cinsinden donanım yazmaç değerlerine dönüştüren, ara adımları ve formülleri izlenebilir otomatik bir hesaplama yönteminin geliştirilmesi.
+ Çalışma anında yapılandırılabilen, hata sınıflandırması, bit düzeyinde zamanlama ölçümü ve hata enjeksiyonu yeteneklerine sahip üreticiden bağımsız bir FPGA IP çekirdeğinin tasarlanması.
+ Geri döngü, bağımsız referans cihazı ve otonom periyodik test ortamlarını tek çatı altında birleştirerek kanal ve bit düzeyinde arıza analizi sunan bir yazılım ortamının geliştirilmesi.

== Çalışmanın organizasyonu

Raporun izleyen bölümleri şu düzende yapılandırılmıştır: @sec:arinc ARINC-429 fiziksel katman parametrelerini ve ölçüm referanslarını, @sec:ip geliştirilen FPGA IP çekirdeğinin mimarisini ve yeteneklerini, @sec:app analiz uygulamasının bileşenlerini sunmaktadır. @sec:zaman alıcı ve verici zamanlama sınırlarının analitik türetimini adım adım ele almaktadır. @sec:senaryo test senaryolarını, doğrulama ortamlarını ve hata kaynağı tespit yöntemini incelemekte; @sec:sonuc sayısal bulguları, doğrulama kanıtlarını ve yöntemin kısıtlarını ortaya koymaktadır. Son olarak @sec:degerlendirme çalışmanın genel bir değerlendirmesini içermektedir.

Metin boyunca aksi belirtilmedikçe sayısal örnekler şu referans çalışma noktası için verilmiştir: *yüksek hız (100 kbps), sistem saati $f = 50$ MHz (±50 ppm), test toleransı $epsilon = 0.05$, hat alıcı HI-8591, FPGA giriş standardı LVCMOS33 ve hat sürücü HI-8597.*

// ================================================================== 2 ARINC
= ARINC-429 fiziksel katman tanımları ve ölçüm referansları <sec:arinc>

== Bit hızı, gerilim seviyeleri ve kodlama

ARINC-429 standardı iki farklı veri hızı tanımlamakta ve aynı iletim hattı üzerinde bu iki hızın bir arada kullanılmasına izin vermemektedir @aim-tutorial. Veri aktarımı, HIGH, NULL ve LOW olmak üzere üç seviyeli bipolar RZ (Return-to-Zero) kodlamasıyla gerçekleştirilir @arinc429: lojik "1" biti ilk yarı süresinde HIGH (+10 V), lojik "0" biti ise LOW (−10 V) seviyesinde iletilir ve her bit ikinci yarıda NULL (0 V) seviyesine döner (@fig:rz). Her bitin NULL seviyesine dönmesi, ayrı bir saat hattına gereksinim duyulmadan bit sınırlarının kendiliğinden eşzamanlanmasına olanak tanır. Ardışık 32 bitlik veri paketleri (ARINC-429 kelimeleri) arasında en az dört bit süresi boyunca NULL seviyesi bulunmalıdır @aim-api. ARINC-429 temel standardının @arinc429 ticari erişim kısıtları nedeniyle, bu çalışmada yer alan fiziksel katman parametreleri standardı referans alan endüstriyel teknik kılavuzlardan @aim-tutorial @aim-api derlenmiştir (@tab:arinc-temel).

#figure(
  table(
    columns: (auto, 1fr, auto),
    align: (left, left, left),
    toprule,
    table.header([*Parametre*], [*Standart değeri*], [*Kaynak*]),
    midrule,
    [Düşük hız (LS)], [12.5 kbps; izin verilen aralık 12–14.5 kbps], [@aim-api, @aim-tutorial s. 11],
    [Yüksek hız (HS)], [100 kbps ± %1], [@aim-api, @aim-tutorial s. 11],
    [Verici çıkış seviyeleri], [HIGH +10 V ± 1 V · NULL 0 V ± 0.5 V · LOW −10 V ± 1 V], [@aim-tutorial s. 11],
    [Alıcı giriş eşikleri], [HIGH +6.5…13 V · NULL +2.5…−2.5 V · LOW −6.5…−13 V], [@aim-tutorial s. 11],
    [Paketler arası boşluk], [En az 4 bit süresi NULL], [@aim-api s. 3],
    [Veri paketi yapısı], [32 bit: Label, SDI, Data, SSM ve Parity], [@aim-tutorial s. 13],
    [Bit iletim sırası], [Label en anlamlı bit (MSB) önce; kalan 24 bit en az anlamlı bit (LSB) önce], [@aim-api s. 4],
    [İletim hattı], [78 Ω blendajlı bükümlü çift; verici çıkış empedansı 75 Ω ± 5 Ω; alıcı giriş empedansı ≥ 8 kΩ; en fazla 20 alıcı], [@aim-tutorial s. 10],
    botrule,
  ),
  caption: [ARINC-429 fiziksel katmanının temel elektriksel ve protokol parametreleri.],
) <tab:arinc-temel>

#figure(
  image("fig/f02_bipolar_rz.svg", width: 100%),
  caption: [Bipolar RZ kodlama örneği: "10110" bit dizisi ve ardından gelen paketler arası boşluk (HS nominal, HI-8597 kenar eğimi 1.5 µs). $X$ ve $Y$ süreleri her bitin yükselen rampa başlangıcından ölçülmektedir.],
) <fig:rz>

== Dalga formu zamanlama parametreleri

Fiziksel dalga formunun zamanlama sınırları ve toleransları AIM teknik kılavuzunun dalga formu parametreleri bölümünde (@aim-tutorial, "Waveform Parameters", s. 12) tanımlanmıştır (@tab:dalga). Bu çalışmada referans alınan HI-8597 hat sürücü entegresinin kenar eğimi değerleri (HS için 1.0/1.5/2.0 µs; LS için 5/10/15 µs) standart sınırlarıyla tam uyumludur @hi8597.

#figure(
  table(
    columns: (auto, auto, 1fr, 1fr),
    align: (left, center, left, left),
    toprule,
    table.header([*Parametre*], [*Sembol*], [*Yüksek hız (HS)*], [*Düşük hız (LS)*]),
    midrule,
    [Bit hızı], $R$, [100 kbps ± %1], [12–14.5 kbps ± %1],
    [Bit süresi], $Y$, [10 µs ± %2.5], [$1\/R$ ± %2.5],
    [½ bit süresi], $X$, [5 µs ± %5], [$Y\/2$ ± %5],
    [Yükselme süresi], $t_r$, [1.5 µs ± 0.5 µs], [10 µs ± 5 µs],
    [Düşme süresi], $t_f$, [1.5 µs ± 0.5 µs], [10 µs ± 5 µs],
    botrule,
  ),
  caption: [ARINC-429 dalga formu zamanlama parametreleri @aim-tutorial.],
) <tab:dalga>

== Ölçüm referans noktaları <sec:olcum>

Zamanlama analizinin en kritik girdisi, $X$ ve $Y$ sürelerinin dalga formu üzerinde hangi referans noktalarından ölçüldüğüdür. İlgili teknik kılavuzdaki dalga formu çizimi (@aim-tutorial, s. 12) vektörel olarak oluşturulduğundan, çizim öğelerinin kesin koordinatları PDF kaynağından doğrudan çıkarılarak ölçüm noktaları doğrulanmıştır (@tab:koordinat). Bu inceleme sonucunda yükselme ve düşme süresi oklarının rampanın %10 ve %90 kesişimlerine, ½ bit süresi ile bit süresi oklarının ise rampaların *başlangıç köşelerine* karşılık geldiği belirlenmiştir.

#figure(
  table(
    columns: (auto, auto, 1fr),
    align: (left, center, left),
    toprule,
    table.header([*Çizim öğesi*], [*$x$ aralığı (pt)*], [*Dalga formundaki karşılığı*]),
    midrule,
    [Rampa köşeleri], [162–207, 270–315], [Yükselen ve düşen rampaların %0 ve %100 köşeleri],
    [Yükselme süresi oku], [167–204], [Yükselen kenarın %10 ve %90 noktaları (166.5; 202.5)],
    [Düşme süresi oku], [274–310], [Düşen kenarın %90 ve %10 noktaları (274.5; 310.5)],
    [½ bit süresi oku], [162–270], [Yükselen rampa başlangıcı → düşen rampa başlangıcı],
    [Bit süresi oku], [162–378], [Yükselen rampa başlangıcı → sonraki bitin rampa başlangıcı],
    botrule,
  ),
  caption: [@aim-tutorial (s. 12) dalga formu çiziminden çıkarılan vektör koordinatları.],
) <tab:koordinat>

Bu doğrulamadan, çalışma boyunca *ARINC-429 standart tanımı* olarak adlandırılan ölçüm modeli elde edilmektedir (@fig:olcum). Yükselen rampanın başlangıç anı $t_(R 0)$, düşen rampanın başlangıç anı $t_(F 0)$ ve izleyen bitin rampa başlangıç anı $t'_(R 0)$ ile gösterildiğinde temel süreler şu şekilde tanımlanır:

$ X = t_(F 0) - t_(R 0), quad quad Y = t'_(R 0) - t_(R 0) $ <eq:xy>

$ t_r = t(0.9 A) - t(0.1 A) quad "(yükselen)", quad quad t_f = t(0.1 A) - t(0.9 A) quad "(düşen)" $ <eq:trtf>

Buna göre %10–%90 genlik tanımı yalnızca yükselme ve düşme süreleri için geçerli olup, $X$ ve $Y$ süreleri rampaların başlangıç köşelerinden ölçülmektedir.

#figure(
  image("fig/f01_olcum_tanimlari.svg", width: 100%),
  caption: [ARINC-429 standart ölçüm tanımları (@aim-tutorial s. 12 şeklinin ölçekli karşılığı, HS nominal). Kare işaretçiler $X$ ve $Y$ referans noktalarını, dairesel işaretçiler ise $t_r$ ve $t_f$ için %10 ve %90 genlik noktalarını göstermektedir.],
) <fig:olcum>

// ================================================================== 3 IP ÇEKİRDEĞİ
= Yapılandırılabilir FPGA IP çekirdeği <sec:ip>

== Mimari yapı

Geliştirilen IP çekirdeği, ARINC-429 arayüzlerini FPGA içinde gözlemlenebilir, ölçülebilir ve test edilebilir kılmak amacıyla tasarlanmıştır. Tüm yapılandırma ve kayıt okuma işlemleri AXI4-Lite arayüzü üzerinden yürütülür (@fig:ip). Çekirdek mimarisi dört ana bileşenden oluşmaktadır:

- *Alıcı (RX) kanalları:* En fazla 16 adet bağımsız alıcı kanalı barındırır; her kanal kendi eşzamanlayıcısına, anlık bozulma (glitch) filtresine, çözücüsüne ve kayıt belleklerine sahiptir.
- *Verici (TX) kanalı:* Veri paketini oluşturur, zamanlayıcı üzerinden gönderim periyodunu denetler, darbe/boşluk sürelerini üretir ve gerektiğinde hattı sabit bir lojik seviyeye zorlar.
- *Verici geri okuma (TX BIT) kanalı:* Verici hattını kart üzerindeki ayrı bir hat alıcısı üzerinden dinleyerek iletilen paketleri doğrulama amacıyla geri okur.
- *Ortak birimler:* Asenkron etkinleşen ve senkron bırakılan reset senkronizörü ile tüm veri paketi ve hata kayıtlarında ortak zaman tabanı sağlayan 64 bitlik zaman damgası sayacını içerir.

#figure(
  image("fig/f10_ip_mimari.svg", width: 100%),
  caption: [Geliştirilen ARINC-429 FPGA IP çekirdeğinin blok mimarisi.],
) <fig:ip>

IP çekirdeği üreticiden bağımsız VHDL diliyle geliştirilmiş olup AMD, Intel ve Microchip FPGA araç zincirleriyle uyumludur. Kanal sayısı, bellek derinlikleri ve sistem saat frekansı sentez öncesinde jenerik parametrelerle belirlenebilir. Bir alıcı, bir verici ve bir verici geri okuma kanalından oluşan temel yapılandırma, AMD Artix-7 ailesinde yaklaşık 3300 LUT ve 10 blok bellek kaynağı tüketmektedir. Tasarımın işlevsel doğruluğu 20 adet VHDL benzetim testi ve 13 adet biçimsel doğrulama kuralıyla teyit edilmiştir.

== Temel yetenekler

IP çekirdeğinin test ve doğrulama sürecine sağladığı donanım yetenekleri @tab:yetenek'te özetlenmiştir. Bu yeteneklerin tamamı, @sec:app'te açıklanan masaüstü uygulaması tarafından yönetilmekte ve analiz edilmektedir.

#figure(
  table(
    columns: (auto, 1fr),
    align: (left, left),
    toprule,
    table.header([*Yetenek*], [*Teknik kapsam*]),
    midrule,
    [Çalışma anında yapılandırma], [Kabul sınırları ve anlık bozulma toleransları FPGA yeniden programlanmadan yazmaçlar üzerinden güncellenebilir; yüksek hız, düşük hız ve kullanıcı tanımlı profiller arasında geçiş yapılabilir. Etkin değerler geri okunarak doğrulanır.],
    [Bit süresi denetimi], [Alınan her bitin aktif darbe (HIGH/LOW) süresi ve toplam bit süresi saat çevrimi çözünürlüğünde ölçülerek belirlenen sınırlarla karşılaştırılır (@sec:cozucu).],
    [Hata sınıflandırma], [Algılanan ihlaller, sekiz fiziksel ve üç doğrulama hata bayrağıyla türüne ve gerçekleştiği bit konumuna göre ayrıntılı biçimde kaydedilir (@tab:hata).],
    [Zaman damgası], [Her veri paketi ve hata kaydı 64 bitlik zaman damgası taşır (50 MHz saat frekansında 20 ns çözünürlük); paket periyodu ve paketler arası boşluk bu kayıtlar üzerinden hassas biçimde hesaplanır.],
    [Bit diyagnostik], [Her bitin aktif darbe, NULL ve anlık bozulma (glitch) süreleri bağımsız olarak ölçülüp kaydedilir; böylece harici bir osiloskop gerekmeden hat zamanlaması incelenebilir.],
    [İstatistik sayaçları], [Alınan ve gönderilen veri paketleri, oluşan hatalar, bellek taşması nedeniyle kaydedilemeyen olaylar ve geri okuma karşılaştırma sonuçları donanım sayaçlarıyla izlenir.],
    [Veri paketi üretimi], [Label, SDI, Data, SSM ve Parity alanlarından 32 bitlik paketler oluşturulabilir; iletim tekil olarak veya donanım zamanlayıcısı üzerinden periyodik biçimde gerçekleştirilebilir.],
    [Kontrollü hata enjeksiyonu], [Ters Parity, standarttan kısa boşluk, uyumsuz bit hızı, sınırın hemen içinde veya dışında kalan darbe süreleri ile hattın HIGH/LOW/NULL seviyelerine zorlanması yoluyla alıcı karar mekanizması sınanır.],
    [Verici geri okuma (TX BIT)], [Gönderilen her veri paketi hat üzerinden geri okunarak iletilen değerle karşılaştırılır; uyuşmazlık ve zaman aşımı durumları ayrı hata bayraklarıyla raporlanır.],
    botrule,
  ),
  caption: [FPGA IP çekirdeğinin temel doğrulama yetenekleri.],
) <tab:yetenek>

== Hata sınıflandırma ve bayrak yapısı <sec:ip-hata>

Hatalar, bit maskesi biçiminde kodlanarak saklanmaktadır; aynı anda birden fazla ihlal meydana geldiğinde ilgili bayraklar birleştirilir ve hiçbir hata olayı kaybolmaz. Her hata kaydı, hata türü maskesini, hatanın oluştuğu bit numarasını ve 64 bitlik zaman damgasını birlikte barındırır (@tab:hata).

#figure(
  table(
    columns: (auto, auto, auto, 1fr),
    align: (center, left, left, left),
    toprule,
    table.header([*Bit*], [*Hata bayrağı*], [*Kaynak birim*], [*Tanım*]),
    midrule,
    [0], [`BUS_FAULT`], [Çözücü], [Hat geçersiz `11` lojik durumunda],
    [1], [`NOISE_VIOLATION`], [Çözücü], [Anlık bozulma (glitch) süresi izin verilen toleransı aştı],
    [2], [`GAP_VIOLATION`], [Çözücü], [Paketler arası boşluk 4 bit süresinden kısa],
    [3], [`BIT_EARLY`], [Çözücü], [Toplam bit süresi `MIN_BIT` sınırından kısa],
    [4], [`PULSE_GLITCH`], [Çözücü], [Aktif darbe süresi `MIN_PULSE` sınırından kısa veya darbe sırasında seviye değişti],
    [5], [`PULSE_STUCK`], [Çözücü], [Aktif darbe süresi `MAX_PULSE` sınırını aştı],
    [6], [`BIT_TIMEOUT`], [Çözücü], [Bit `MAX_BIT` süresi içinde tamamlanmadı],
    [7], [`PARITY`], [Çözücü], [Parity hatası tespit edildi; veri paketi geçersiz sayıldı],
    midrule,
    [8], [`WORD_MISMATCH`], [Karşılaştırıcı], [Hattan geri okunan veri paketi gönderilen paketle uyuşmadı],
    [9], [`NO_ECHO`], [Karşılaştırıcı], [Gönderilen veri paketi zaman aşımı süresi içinde geri okunamadı],
    [10], [`UNEXPECTED_WORD`], [Karşılaştırıcı], [Verici gönderimi olmaksızın beklenmeyen bir veri paketi algılandı],
    botrule,
  ),
  caption: [IP çekirdeğinin hata bayrakları. Bit 0–7 tüm alıcı kanallarında üretilen fiziksel hataları, bit 8–10 ise yalnızca verici geri okuma (TX BIT) kanalında üretilen doğrulama hatalarını göstermektedir.],
) <tab:hata>

// ================================================================== 4 UYGULAMA
= #app-full <sec:app>

== Yazılım mimarisi ve çalışma modları

#app-full, AXIL Studio Debug Bridge haberleşme katmanı üzerinden FPGA IP çekirdeğine erişen bir masaüstü analiz ortamıdır; seri bağlantı yönetimi ve AXI4-Lite yazmaç erişimi bu ara katman tarafından sağlanır. Uygulama, geliştirme ve doğrulama sürecinin farklı aşamalarını desteklemek üzere üç çalışma modu sunmaktadır:

- *Bağlı mod:* Debug Bridge üzerinden gerçek donanıma doğrudan erişim sağlayarak canlı yapılandırma, uyarım ve veri toplama işlemlerini yürütür.
- *Çevrimdışı mod:* Donanım bağlantısı olmaksızın zamanlama sınırlarının hesaplanmasına ve önceden kaydedilmiş ölçüm oturumlarının incelenmesine olanak tanır.
- *Simülatör mod:* IP çekirdeğinin yazmaç davranışını taklit eden dahili bir yazılım simülatörüyle çalışarak donanım gereksinimi olmadan arayüz doğrulaması ve senaryo provası yapılmasını sağlar. Bu raporda sunulan ekran görüntüleri, simülatör modunda üretilen temsili verilerle alınmıştır.

Arayüz; yapılandırma ve hesap (*Config*), donanım kontrolü (*Kontrol*), alıcı kayıt analizi (*RX Okunan Veriler*), verici geçmişi ve geri okuma (*TX Gönderilen Veriler*) ile otomatik test yürütme (*Test*) olmak üzere beş ana modülden oluşmaktadır. Metin içinde geçen sekme adları, uygulamadaki karşılıklarıyla tutarlılık sağlamak amacıyla orijinal biçimleriyle korunmuştur.

== Yapılandırma ve izlenebilir sınır hesabı <sec:app-config>

Config modülü (@fig:s-config), sistem saati, ARINC hız profili, hat alıcı ve hat sürücü entegreleri, FPGA giriş/çıkış standartları, test toleransı ve anlık bozulma filtresi parametrelerinden hareketle kabul sınırlarını dinamik olarak hesaplar. Her parametre değişikliğinde zamanlama modeli anlık olarak yeniden çalıştırılır; tutarlılık kontrollerinin sonuçları ile hesaplanan yazmaç değerleri, Debug Bridge yazmaç adları ve adresleriyle eşleştirilmiş biçimde sunulur.

#figure(
  shot("s01_config_rx_kontroller"),
  caption: [Config sekmesi: bileşen profillerinin seçimi (sol), alıcı tutarlılık kontrolleri ve hesaplanan donanım yazmaç değerleri (sağ).],
) <fig:s-config>

Her donanım bileşeni, ilgili veri sayfası parametrelerinin girildiği profil pencereleri aracılığıyla tanımlanır (@fig:s-profil). ARINC profilleri bit hızı aralığını, toleransları, kenar eğimlerini ve alıcı giriş genlik aralığını; hat alıcı profili ise karar eşiklerini, yayılım gecikmelerini, çıkış geçiş sürelerini ve besleme gerilimi aralığını kapsar. ½ bit süresinin ölçüm referansı da bu aşamada belirlenir (@sec:xref). Bu yapı sayesinde tasarıma yeni bir alıcı veya sürücü entegresi eklendiğinde yalnızca veri sayfası değerlerinin profil olarak tanımlanması yeterlidir.

#figure(
  grid(columns: 1, row-gutter: 6pt,
    shot("s07_dlg_arinc_profilleri"),
    grid(columns: (1fr, 1fr), column-gutter: 6pt, shot("s08_dlg_alici_entegre"), shot("s11_dlg_line_driver")),
  ),
  caption: [Bileşen profil tanımları: ARINC hız profilleri ve ½ bit süresi ölçüm referansı (üstte), hat alıcı profili (altta solda) ve hat sürücü profili (altta sağda).],
) <fig:s-profil>

Zamanlama analizinin tüm ara çıktıları en kötü durum ve nominal koşullar ($P_"min"$, NOM, $P_"max"$) için ayrıntılı olarak listelenir (@fig:s-ara). Seçilen herhangi bir ara değerin matematiksel ifadesi, sembol tanımları ve sayısal çözümü ayrı bir formül penceresinde görüntülenebilir (@fig:s-formul). Bu izlenebilirlik mekanizması, donanıma yüklenen her yazmaç değerinin tasarım gözden geçirme ve sertifikasyon süreçlerinde doğrudan gerekçelendirilmesine olanak tanır. Aynı yapı verici tarafında da FPGA çıkışından hat sürücü üzerinden hatta kadar olan zincirin hesabını ve verici yazmaç değerlerini üretir (@fig:s-tx).

#figure(
  shot("s02_config_rx_ara_hesaplar"),
  caption: [Zamanlama analizinin ara çıktıları: eşik sapmaları, kenar gecikmeleri ve FPGA girişinde görülen süreler.],
) <fig:s-ara>

#figure(
  grid(columns: (1fr, 1fr), column-gutter: 6pt, shot("s04_formul_pulse"), shot("s05_formul_esik")),
  caption: [İzlenebilir formül pencereleri: FPGA girişinde görülen aktif darbe süresi (solda) ve yükselen kenar eşik sapması (sağda).],
) <fig:s-formul>

#figure(
  shot("s06_config_tx"),
  caption: [Config sekmesi verici görünümü: elektriksel tutarlılık kontrolleri ve hesaplanan verici yazmaç değerleri.],
) <fig:s-tx>

== Grafiksel tek bit zamanlama analizi

Tek bit analizi grafikleri; analog hat rampasını, hat alıcı karar eşiklerini, eşik kesişim anlarını ve FPGA girişinde oluşan sayısal darbe formunu uç durumlar ($P_"min"$, $P_"max"$) ile nominal durum için bir arada görselleştirir (@fig:s-tekbit). Grafik üzerinde ½ bit ölçüm noktaları, yükselme/düşme süreleri ve kenar gecikmeleri ölçü oklarıyla gösterilmekte; fiziksel darbe süresi ile test ve saat toleransları eklenmiş yazmaç sınırı doğrudan karşılaştırılmaktadır. Verici yolunda da FPGA çıkışı ile hat sürücü çıkışının eşzamanlı karşılaştırması aynı yöntemle sunulmaktadır.

#figure(
  grid(columns: 1, row-gutter: 6pt, shot("s12_grafik_rx_tek_bit_min"), shot("s15_grafik_tx_tek_bit")),
  caption: [Grafiksel tek bit analizi: alıcı için en kısa darbe durumu (üstte) ve verici için nominal durum (altta).],
) <fig:s-tekbit>

== Donanım kontrolü ve durum denetimi <sec:app-kontrol>

Kontrol modülü (@fig:s-kontrol), hesaplanan yapılandırmanın IP çekirdeğine yüklenmesini, kayıt belleklerinin okunmasını ve vericinin canlı olarak yönetilmesini sağlar. Alıcı yazmaçları donanıma aktarıldıktan sonra geri okunarak beklenen değerlerle alan bazında karşılaştırılır (@fig:s-aktif); böylece yapılandırma bütünlüğü doğrulanır.

#figure(
  shot("s17_kontrol"),
  caption: [Kontrol sekmesi: alıcı kanal yönetimi ve okuma kapsamı (solda), verici canlı kontrolü (sağda) ve işlem günlüğü.],
) <fig:s-kontrol>

Ölçüm öncesinde alıcı veya verici kanalının kayıt oluşturmasını engelleyebilecek donanım durumlarını erken aşamada yakalamak amacıyla otomatik bir durum denetimi gerçekleştirilir (@fig:s-ip). Bu denetim; kayıt biriminin kapalı ya da dondurulmuş olmasını, hattın sürekli geçersiz `11` seviyesinde kalmasını (ters bağlı alıcı çıkışı veya besleme eksikliği belirtisi), çözücünün eşzamanlama beklemesini, hatta sinyal bulunmamasını ve IP çekirdeği sürümü ile saat frekansı uyuşmazlıklarını tespit ederek tek adımda düzeltme önerisi sunar.

#figure(
  shot("s19_ip_durumu", w: 82%),
  caption: [IP çekirdeği durum denetimi: reset sonrası kayıt birimlerinin kapalı olduğu saptanmış ve düzeltme önerisi sunulmuştur.],
) <fig:s-ip>

#figure(
  shot("s18_aktif_rx_config", w: 85%),
  caption: [Donanımda etkin olan alıcı yapılandırmasının hesaplanan beklenen değerlerle geri okuma karşılaştırması.],
) <fig:s-aktif>

== Alıcı kayıtlarının çoklu görünüm analizi

IP çekirdeğinden okunan kayıtlar, *RX Okunan Veriler* sekmesinde birbirini tamamlayan beş analitik görünümde incelenmektedir:

- *Veri paketi listesi (@fig:s-word):* Alınan her 32 bitlik paketin Label, SDI, Data, SSM ve Parity alanlarını, zaman damgasını, ardışık paket periyodunu ve paketler arası boşluğu gösterir. Her ölçüm, etkin yapılandırma sınırlarıyla karşılaştırılarak geçti/kaldı biçiminde işaretlenir ve karar gerekçesi sunulur.
- *Dalga formu ve bit diyagnostik görünümleri (@fig:s-dalga, @fig:s-bit):* Seçilen veri paketinin gerçek ölçülen bit süreleriyle yeniden oluşturulmuş dalga formunu alan sınırlarıyla birlikte çizer; bit diyagnostik tablosu ise her bir bitin aktif darbe (HIGH/LOW), NULL, toplam bit ve anlık bozulma sürelerini sayısal olarak listeler.
- *Hata listesi ve istatistik görünümü (@fig:s-hata):* Algılanan her hatanın zaman damgasını, hata bayrağını, oluştuğu bit konumunu ve ilişkili veri içeriğini raporlar; istatistik görünümü ise genel hata oranını, bellek doluluğunu ve okuma tutarlılığı kontrollerini özetler. Başarısız kontrollerde kayıt biriminin kapalı olması, A/B hattının ters bağlanması veya sinyal yokluğu gibi olası arıza nedenleri otomatik olarak önerilir.

#figure(
  shot("s20_rx_word_listesi"),
  caption: [Veri paketi listesi: paket alanları, zamanlama ölçümleri ve kabul sınırlarına göre geçti/kaldı değerlendirmesi.],
) <fig:s-word>

#figure(
  shot("s21_rx_word_dalga"),
  caption: [Dalga formu görünümü: bit diyagnostik kayıtlarındaki ölçülen sürelerle yeniden oluşturulan veri paketi ve alan sınırları.],
) <fig:s-dalga>

#figure(
  shot("s22_rx_bit_diagnostic"),
  caption: [Bit diyagnostik görünümü: her bit için ölçülen aktif darbe, NULL, toplam bit ve anlık bozulma süreleri.],
) <fig:s-bit>

#figure(
  grid(columns: (1fr, 1fr), column-gutter: 6pt, shot("s23_rx_error_listesi"), shot("s24_rx_istatistik")),
  caption: [Hata kayıt listesi (solda) ile istatistik özeti ve okuma tutarlılığı kontrolleri (sağda).],
) <fig:s-hata>

== Verici kontrolü, geri okuma ve kayıt arşivleme

Verici canlı kontrol paneli (@fig:s-txcanli); veri paketlerinin alan bazında veya doğrudan 32 bit değer olarak oluşturulmasına, Parity türünün belirlenmesine, başlangıç gecikmesi, periyot ve paket sayısıyla zamanlayıcı tabanlı iletim başlatılmasına ve hattın HIGH, NULL, LOW ya da yüksek empedans durumlarına zorlanmasına olanak tanır. İletim geçmişi ve verici geri okuma (TX BIT) kanalının karşılaştırma sayaçları *TX Gönderilen Veriler* sekmesinde izlenir (@fig:s-txgonder).

#figure(
  shot("s25_tx_canli_kontrol"),
  caption: [Verici canlı kontrol paneli: veri paketi oluşturucu, periyodik zamanlayıcı ve hat seviyesi zorlama kontrolleri.],
) <fig:s-txcanli>

#figure(
  shot("s26_tx_gonderilen"),
  caption: [TX Gönderilen Veriler görünümü: gönderim geçmişi ve verici geri okuma (TX BIT) karşılaştırma sayaçları.],
) <fig:s-txgonder>

Testlerin tekrarlanabilirliğini ve izlenebilirliğini desteklemek amacıyla yapılandırma parametreleri, tüm ölçüm oturumları ve gönderim geçmişi tek bir proje dosyasında (`.a429proj`) arşivlenebilir. Ayrıca yapılandırma (`.a429cfg`) ve münferit ölçüm oturumları (`.a429read`) bağımsız olarak dışa aktarılabilir; test çıktıları ise düz metin veya JSON formatında raporlanabilir.

// ================================================================== 5 ZAMANLAMA
= Zamanlama analizi ve sınır hesaplamaları <sec:zaman>

Bu bölümde, alıcı çözücüsüne yüklenecek kabul sınırları ile vericinin iletim hattında oluşturacağı dalga formu süreleri analitik olarak türetilmektedir. Model, sinyal zincirindeki zamanlama sapmalarını dört fiziksel aşamada incelemektedir (@fig:zincir): eşik sapması, kenar yayılım gecikmesi, FPGA giriş eşiğinin etkisi ve saat kuantalama çözünürlüğü. Hesaplama zincirindeki her ara değer, analiz uygulamasında doğrudan ara sonuç ve formül pencereleri aracılığıyla izlenebilmektedir (@fig:s-ara, @fig:s-formul).

#figure(
  image("fig/f03_sinyal_zinciri.svg", width: 100%),
  caption: [ARINC-429 diferansiyel hattından FPGA alıcı çözücüsüne kadar sinyal zinciri ve her aşamanın darbe süresine katkısı.],
) <fig:zincir>

== Model varsayımları <sec:varsayim>

Analitik türetimde aşağıdaki dört temel varsayım benimsenmiştir:

/ V1 — Doğrusal rampa yaklaşımı: Diferansiyel hat geçiş kenarlarının doğrusal olduğu kabul edilmektedir. Gerçek fiziksel kenarlar RC karakteristiği sergileyebilse de %10–%90 ölçüm tanımı bu sapmayı sınırlandırmaktadır.
/ V2 — Rampa oranı: Doğrusal bir geçişte %10–%90 genlik aralığı tam rampanın $k = 0.8$'ine karşılık gelir. Dolayısıyla tam rampa süreleri $T_r = t_r \/ k$ ve $T_f = t_f \/ k$ olarak elde edilir (örneğin HS nominal durumda $T_r = 1.5 \/ 0.8 = 1.875$ µs).
/ V3 — İletim hattı etkileri: Kablo uzunluğu, bağlantı kolları ve alıcı yük sayısı ayrıca modellenmemekte; bu etkenlerin genlik ve eğim üzerindeki sonuçları $A_"MIN"…A_"MAX" = 6.5…13$ V genlik aralığı ile kenar eğimi toleransları içinde kapsanmaktadır.
/ V4 — En kötü durum zarfı: Her zamanlama büyüklüğü için üç çalışma durumu hesaplanır: tüm fiziksel etkilerin aktif darbe süresini kısalttığı en kısa darbe durumu ($P_"min"$), tipik parametrelerin kullanıldığı nominal durum (NOM) ve tüm etkilerin süreyi uzattığı en uzun darbe durumu ($P_"max"$).

== Alıcı (RX) kabul sınırlarının hesabı <sec:rx>

=== Bit süresi ve ½ bit süresi sınırları

ARINC-429 standardının izin verdiği en kısa ve en uzun $Y$ ile $X$ süreleri, profilin bit hızı sınırlarından ve bağıl zamanlama toleranslarından hesaplanır ($R$ kbps cinsinden verildiğinden $1000\/R$ terimi süreyi µs biriminde verir):

$ T_("bit,MIN") = 1000 / R_"MAX" (1 - delta_"bit"), quad T_("bit,NOM") = 1000 / R_"NOM", quad T_("bit,MAX") = 1000 / R_"MIN" (1 + delta_"bit") $ <eq:tbit>

$ T_(1\/2,"MIN") = 1000 / (2 R_"MAX") (1 - delta_(1\/2)), quad T_(1\/2,"NOM") = T_("bit,NOM") / 2, quad T_(1\/2,"MAX") = 1000 / (2 R_"MIN") (1 + delta_(1\/2)) $ <eq:thalf>

En kısa süre sınırı (MIN) profilin en yüksek bit hızından, en uzun süre sınırı (MAX) ise en düşük bit hızından türetilir; çünkü düşük hız profilinde (12–14.5 kbps) alıcının bu aralıktaki tüm hızları kabul etmesi gerekmektedir. ±%1'lik saat hızı toleransı ayrıca eklenmez; zira yüksek hızda 100 kbps ± %1 aralığı 9.90–10.10 µs bit süresine karşılık gelmekte ve halihazırda ±%2.5'lik $Y$ tolerans bandı (9.75–10.25 µs) içinde kalmaktadır (@tab:tbit).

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
  caption: [ARINC-429 profilleri için bit süresi ve ½ bit süresi sınırları (µs).],
) <tab:tbit>

=== ½ bit süresinin ölçüm referansı <sec:xref>

Eşik sapmasının analitik ifadesi, $X$ süresinin geçiş rampası üzerindeki başlangıç ve bitiş konumlarına bağlıdır. Bu konumlar iki boyutsuz katsayıyla parametrize edilmiştir: $c_r$, $X$'in başladığı noktanın yükselen rampa üzerindeki göreli konumunu; $c_f$ ise $X$'in sona erdiği noktanın düşen geçiş üzerindeki göreli seviyesini ($A$'ya oran olarak) tanımlar. Uygulama iki ölçüm referansı sunmaktadır (@tab:cref); varsayılan *ARINC 429 Standart* seçeneği, @sec:olcum'te vektörel olarak doğrulanan tanımın doğrudan karşılığıdır.

#figure(
  table(
    columns: (auto, 1fr, 1fr, auto, auto),
    align: (left, left, left, center, center),
    toprule,
    table.header([*Seçenek*], [*$X$'in başlangıcı*], [*$X$'in bitişi*], [$c_r$], [$c_f$]),
    midrule,
    [*ARINC 429 Standart* (varsayılan)], [Yükselen rampanın başlangıcı (%0)], [Düşen rampanın başlangıcı (%100 seviyesi)], [0], [1],
    [%50 – %50], [Yükselen kenarın %50 noktası], [Düşen kenarın %50 noktası], [0.5], [0.5],
    botrule,
  ),
  caption: [½ bit süresi ölçüm referansı seçenekleri (adlandırmalar uygulama arayüzüyle uyumludur).],
) <tab:cref>

=== Eşik sapması <sec:esik>

Zaman referansı yükselen rampanın başlangıç anı ($t_(R 0) = 0$) kabul edilsin. Giriş sinyali $T_r$ süresi boyunca 0'dan $A$ genliğine doğrusal biçimde yükseldiğinden, hat alıcısının veri (ONE/ZERO) kararını verdiği an giriş geriliminin $V_1$ eşiğini aştığı andır:

$ t_"on" = V_1 / A dot T_r = V_1 / A dot t_r / k $ <eq:ton>

Yükselen kenarda $X$ süresi $c_r T_r$ anında başlamaktadır; hat alıcı aktif darbe (HIGH/LOW) bölümünü bu referanstan $(V_1\/A - c_r) T_r$ kadar geç başlattığından ölçülen süre bu miktar kadar kısalır. Düşen kenarda ise $X$, düşen geçişin $c_f$ seviyesinde sona erer; dolayısıyla düşen rampa bu referanstan $(1 - c_f) T_f$ kadar önce başlamıştır. Giriş gerilimi rampa başlangıcından $(1 - V_N\/A) T_f$ sonra $V_N$ eşiğinin altına indiğinden, düşen kenardaki karar anı $X$'in bitişinden $(c_f - V_N\/A) T_f$ kadar sonra gerçekleşir ve ölçülen süre bu miktar kadar uzar:

$ x = V_1 / A - c_r, quad E_r = -x dot t_r / k ; quad quad y = c_f - V_N / A, quad E_f = y dot t_f / k $ <eq:esik>

ARINC-429 standart ölçüm tanımında ($c_r = 0$, $c_f = 1$) @eq:esik ifadesi şu biçime sadeleşir:

$ E_r = - V_1 / A dot t_r / k, quad quad E_f = (1 - V_N / A) dot t_f / k $ <eq:esik-std>

Buna göre $|E_r|$ yükselen rampa başlangıcından $V_1$ eşiğine kadar geçen süreyi, $E_f$ ise düşen rampa başlangıcından $V_N$ eşiğine kadar geçen süreyi temsil etmektedir (@fig:esik-hs).

En kötü durum sınır koşulları şu şekilde oluşturulur: $P_"min"$ için $x$ en büyük, $y$ ise en küçük değerinde seçilir; $P_"max"$ için tam tersi uygulanır. Kenar eğimi için her iki uç değer ($t_"MIN"$ ve $t_"MAX"$) denenerek darbe süresini en çok kısaltan veya uzatan sonuç alınır; böylece $x$ ve $y$'nin işaretinden bağımsız olarak doğru uç değer garanti edilir (@tab:kose). HI-8591 hat alıcısının elektriksel parametreleri @tab:hi8591'da, yüksek hız (HS) profili için sayısal sonuçlar ise @tab:esik-hs'de verilmiştir.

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
  caption: [Eşik sapması hesabında uç durum parametrelerinin seçimi. Nominal durumda $A = 10$ V alınır @hi8591.],
) <tab:kose>

#figure(
  table(
    columns: (auto, auto, auto, auto, 1fr),
    align: (left, center, center, center, left),
    toprule,
    table.header([*Parametre*], [*MIN*], [*NOM*], [*MAX*], [*Kaynak / nitelik*]),
    midrule,
    [$V_1$ (V)], [5.5], [6.0], [*6.5*], [NOM ve MAX @hi8591 s. 1–2 (MAX veri sayfası garantisi); MIN varsayım],
    [$V_N$ (V)], [*2.5*], [3.3], [4.0], [NOM ve MIN @hi8591 s. 1–2 (MIN veri sayfası garantisi); MAX varsayım],
    [$t_"PLH"$, $t_"PHL"$ (ns)], [0], [600], [*1000*], [@hi8591 s. 4 ($V_"CC" = 3.3$ V ± %10); MIN fiziksel alt sınır],
    [$t_"rr"$, $t_"fr"$ (ns)], [0], [15], [*50*], [@hi8591 s. 4, %10–%90, $C_L = 50$ pF],
    [$V_"CC"$ (V)], [2.97], [3.3], [3.63], [@hi8591, 3.3 V ± %10],
    [$V_"OH,MIN"$ / $V_"OL,MAX"$ (V)], [2.4 / 0.4], [], [], [@hi8591 VOH2 / VOL2],
    botrule,
  ),
  caption: [HI-8591 hat alıcı entegresinin elektriksel parametreleri. Kalın yazılan değerler üretici veri sayfası garantisidir. Seçilen uç durumlarda $V_1 - V_N$ farkı 2.5 V ve 3.0 V olup veri sayfasında belirtilen en az 2 V histerezis koşuluyla uyumludur.],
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
  caption: [Yüksek hız (HS) profili için eşik sapması değerleri, ARINC-429 standart tanımı ($c_r = 0$, $c_f = 1$).],
) <tab:esik-hs>

$P_"min"$ durumunda $V_(1,"MAX") = A_"MIN" = 6.5$ V ($x = 1$) olduğundan hat alıcısı aktif darbeyi ancak yükselen rampanın tepe noktasında algılayabilmektedir. Hem ARINC-429 standardı hem de HI-8591 veri sayfası bu çalışma noktasını garanti ettiği için $P_"min"$ sınırı bu değerin altına inemez. Düşük hız (LS 12.5 kbps) profilinde aynı $x$ ve $y$ katsayıları ile 5/10/15 µs kenar eğimleri kullanıldığında $E_r = -18.750 \/ -7.500 \/ -2.644$ µs ve $E_f = 2.404 \/ 8.375 \/ 15.144$ µs elde edilmektedir (@fig:esik-ls).

#figure(
  image("fig/f04_rx_esik_hs.svg", width: 100%),
  caption: [Yüksek hız (HS) profili için giriş rampası, hat alıcı karar eşikleri ve FPGA girişinde oluşan sayısal darbe. Kare işaretçiler $X$ ölçüm noktalarını, siyah daireler eşik kesişimlerini göstermektedir; alt izler $D_r$ ve $D_f$ gecikmeleri eklenmiş FPGA giriş sinyalidir.],
) <fig:esik-hs>

#figure(
  image("fig/f05_rx_esik_ls.svg", width: 100%),
  caption: [Düşük hız (LS 12.5 kbps) profili için giriş rampası, eşik kesişimleri ve FPGA giriş sinyalinin karşılığı.],
) <fig:esik-ls>

=== FPGA giriş eşiğinin göreli konumu

Hat alıcı entegresinin çıkışı 0 ile $V_"CC"$ arasında salınırken FPGA giriş tamponu kenar geçişini $V_"IL,MAX"$ ile $V_"IH,MIN"$ aralığındaki bir gerilim düzeyinde algılar. Giriş eşiğinin toplam çıkış salınımına oranı üç çalışma durumu için şu şekilde hesaplanır:

$ v_"low" = V_"IL" / V_"CC,MAX", quad quad v_"NOM" = (V_"IL" + V_"IH") / (2 V_"CC,NOM"), quad quad v_"high" = V_"IH" / V_"CC,MIN" $ <eq:v>

LVCMOS33 standardı @jesd8c için bu oranlar $v_"low" = 0.8\/3.63 = 0.22039$, $v_"NOM" = 1.4\/3.3 = 0.42424$ ve $v_"high" = 2.0\/2.97 = 0.67340$ olarak bulunur. $P_"min"$ durumunda her iki kenar için aynı yüksek fiziksel eşik ($v_"high"$) kullanılır; böylece yükselen kenar en geç, düşen kenar ise en erken anda algılanarak darbe süresi en aza indirilir. $P_"max"$ durumunda ise simetrik olarak $v_"low"$ oranı seçilir.

=== Kenar gecikmesi

HI-8591 veri sayfasındaki Şekil 3 @hi8591, $t_"PLH"$ ve $t_"PHL"$ yayılım gecikmelerini diferansiyel giriş kenarından çıkış kenarına kadar tanımlamakta ancak referans yüzde seviyesini açıkça belirtmemektedir. Geliştirilen modelde bu gecikme, karşılaştırıcının eşik geçiş anından çıkış sinyalinin %50 noktasına kadar geçen süre olarak yorumlanmıştır; çünkü veri sayfasındaki test koşulunda giriş eğimi verilmemiş olup giriş eğiminden bağımsız tek anlamlı başlangıç referansı eşik geçiş anıdır (giriş eğiminin etkisi halihazırda @sec:esik'te modellenmiştir).

Alıcı çıkışı $t$ ($t_"rr"$ veya $t_"fr"$, %10–%90) süresinde doğrusal olarak değişmekte olup tam çıkış rampası $t\/0.8$ sürmektedir. FPGA giriş eşiği $v$, çıkışın %50 noktasından yükselen kenarda $(v - 0.5) t\/0.8$ kadar sonra, düşen kenarda ise aynı süre kadar önce gerçekleşir. Fiziksel nedensellik gereği çıkış rampası eşik geçiş anından önce başlayamayacağından %50 geçiş noktası en erken $0.5 t\/0.8$ anında oluşabilir:

$ G_r (t_P, t, v) = max(t_P, (0.5 t) / 0.8) + ((v - 0.5) t) / 0.8, quad quad G_f (t_P, t, v) = max(t_P, (0.5 t) / 0.8) + ((0.5 - v) t) / 0.8 $ <eq:g>

$G$ fonksiyonu $t$ değişkenine göre parçalı doğrusal ve dış bükey bir yapı sergiler (@fig:gecikme). Dolayısıyla maksimum değeri geçiş süresi aralığının uç noktalarında, minimum değeri ise uç noktalarda ya da $t = 1.6 t_P$ kırılma noktasında elde edilir; hesaplama algoritması bu kritik noktaları ayrı ayrı değerlendirir. $P_"min"$ durumu için en büyük $D_r$ ile en küçük $D_f$, $P_"max"$ durumu içinse bunun tersi seçilir (@tab:gecikme). Bu gecikmeler veri hızından bağımsızdır.

#figure(
  image("fig/f06_kenar_gecikmesi.svg", width: 72%),
  caption: [Eşik geçiş anından FPGA algılama anına kadar olan kenar gecikmesi $G(t_P, t, v)$ (@eq:g). Gölgeli alan HI-8591'in %10–%90 çıkış geçiş süresi aralığını göstermektedir.],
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
  caption: [Kenar gecikmesinin uç ve nominal değerleri (yüksek hız ve düşük hız profilleri için ortaktır).],
) <tab:gecikme>

=== FPGA girişinde görülen aktif darbe, NULL ve bit süreleri

Önceki aşamalarda hesaplanan tüm eşik sapmaları ve kenar gecikmeleri birleştirildiğinde FPGA girişinde gözlemlenecek aktif darbe (HIGH/LOW) süresi elde edilir:

$ P = T_(1\/2) + E_r + E_f + D_f - D_r $ <eq:pulse>

Ardışık iki bitin yükselen kenarları aynı yayılım ve eşik gecikmesiyle kaydığından toplam bit süresi bu kaymalardan etkilenmez:

$ B = T_"bit" $ <eq:bit>

NULL süresi alıcı çözücüsünde bağımsız bir sınır yazmacıyla kısıtlanmamaktadır (@sec:cozucu); bunun yerine türetilmiş NULL sınırları, bit süresi ile aktif darbe süresi sınırlarının en kötü durum birleşiminden hesaplanır ve yalnızca anlık bozulma toleransları ile tutarlılık denetimlerinde kullanılır:

$ N_"MIN" = max(0, B_"MIN" - P_"MAX"), quad N_"NOM" = B_"NOM" - P_"NOM", quad N_"MAX" = B_"MAX" - P_"MIN" $ <eq:null>

#figure(
  image("fig/f07_pulse_butcesi.svg", width: 100%),
  caption: [FPGA girişindeki aktif darbe süresinin bileşen bazında bütçesi (@eq:pulse): (a)–(c) HS, (d)–(f) LS 12.5 kbps. Gri sütun $T_(1\/2)$ temel süresini, mavi sütunlar süreyi uzatan, turuncu sütunlar ise kısaltan fiziksel etkileri göstermektedir.],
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
  caption: [FPGA girişinde gözlemlenen aktif darbe ($P$), bit ($B$) ve türetilmiş NULL ($N$) süreleri (µs).],
) <tab:pulse>

=== Test toleransı ve saat çözünürlüğü

Mikrosaniye cinsinden hesaplanan sınırlar, sınır noktasındaki geçerli bir bitin hiçbir koşulda reddedilmeyeceği biçimde saat çevrimine dönüştürülür. Bu işlemde önce fiziksel sınır $epsilon$ güvenlik payı kadar genişletilir, ardından osilatör frekans toleransının en kötü yönü uygulanır:

$ f_"lo" = f (1 - "ppm" / 10^6), quad quad f_"hi" = f (1 + "ppm" / 10^6) $ <eq:fclk>

$ C_"MIN" = floor(S_"MIN" (1 - epsilon) dot f_"lo"), quad quad C_"MAX" = ceil(S_"MAX" (1 + epsilon) dot f_"hi") $ <eq:clk>

Burada $S$, ilgili zamanlama sınırını ($P$, $B$ veya $N$) ifade eder. Alt sınırda ($C_"MIN"$) $f_"lo"$ frekansı ve aşağı yuvarlama kullanılır; zira saat yavaşladığında aynı fiziksel süre daha az saat çevrimiyle sayılır ve aşağı yuvarlama kabul penceresini koruyucu yönde genişletir. Üst sınırda ($C_"MAX"$) ise simetrik biçimde $f_"hi"$ ve yukarı yuvarlama tercih edilir. 50 MHz (±50 ppm) çalışma noktasında $f_"lo" = 49.9975$ MHz ve $f_"hi" = 50.0025$ MHz olup elde edilen saat çevrimi değerleri @tab:clk'te ve uygulama ekranında (@fig:s-sure) gösterilmiştir.

#figure(
  table(
    columns: (auto, 1fr, 1fr, auto),
    align: (left, left, left, right),
    toprule,
    table.header([*HS*], [*µs ($epsilon$ dahil)*], [*$times f$*], [*clk*]),
    midrule,
    [En kısa darbe (HIGH/LOW)], [$1.71993 dot 0.95 = 1.63394$], [$times 49.9975 = 81.69$], [*81*],
    [En uzun darbe (HIGH/LOW)], [$7.75786 dot 1.05 = 8.14575$], [$times 50.0025 = 407.31$], [*408*],
    [En kısa bit], [$9.75 dot 0.95 = 9.2625$], [$times 49.9975 = 463.10$], [*463*],
    [En uzun bit], [$10.25 dot 1.05 = 10.7625$], [$times 50.0025 = 538.15$], [*539*],
    midrule,
    [En kısa NULL (türetilmiş)], [$1.99214 dot 0.95 = 1.89253$], [$times 49.9975 = 94.62$], [94],
    [En uzun NULL (türetilmiş)], [$8.53007 dot 1.05 = 8.95657$], [$times 50.0025 = 447.85$], [448],
    botrule,
  ),
  caption: [Yüksek hız (HS) profili için saat çevrimi sınırları. İlk dört satır çözücü yazmaçlarına (`min_pulse`, `max_pulse`, `min_bit`, `max_bit`) yüklenir; NULL değerleri yalnızca türetilmiş sınırlarda kullanılır.],
) <tab:clk>

#figure(
  shot("s03_config_rx_sureler"),
  caption: [Uygulama arayüzünde test toleransı ve saat toleransı eklenmiş süreler ile saat çevrimi karşılıkları (@tab:clk ile birebir uyumludur).],
) <fig:s-sure>

Düşük hız (LS 12.5 kbps) profilinde en kısa ve en uzun aktif darbe sınırları 980 / 2915 clk, bit süresi sınırları 3704 / 4306 clk, türetilmiş NULL sınırları ise 1067 / 3222 clk olarak hesaplanmaktadır.

=== Çözücünün bit süresi denetimi <sec:cozucu>

IP çekirdeğindeki alıcı çözücüsü, hesaplanan bu sınırları tek bir bit sayacı üzerinden denetler. Sayaç, bitin aktif darbe (HIGH/LOW) bölümünün ilk saat çevriminde başlar ve NULL bölümünde sıfırlanmaksızın saymayı sürdürür; izleyen bitin başlangıç kenarında sayaç değeri doğrudan toplam bit süresini verir. Çözücüye yüklenen zamanlama sınırları yalnızca dört yazmaçtan oluşur: aktif darbe süresi için `min_pulse` ve `max_pulse`, toplam bit süresi için `min_bit` ve `max_bit` (@tab:cozucu).

#figure(
  table(
    columns: (auto, auto, 1fr),
    align: (left, left, left),
    toprule,
    table.header([*Bitin bölümü*], [*İhlal / tamamlanma koşulu*], [*Üretilen hata bayrağı / sonuç*]),
    midrule,
    [Aktif darbe (HIGH/LOW) süresince], [sayaç ≥ `max_pulse`], [`PULSE_STUCK`],
    [Aktif darbe → NULL geçişinde], [sayaç < `min_pulse`], [`PULSE_GLITCH`],
    [NULL → sonraki bit geçişinde], [sayaç < `min_bit`], [`BIT_EARLY`],
    [NULL süresince], [sayaç ≥ `max_bit`], [`BIT_TIMEOUT`],
    [32. bitten sonra], [≥ 4 · `min_bit` NULL], [Veri paketi tamamlanır; boşluk süresi ölçülür],
    botrule,
  ),
  caption: [Alıcı çözücüsünün saat çevrimi tabanlı zamanlama denetimleri.],
) <tab:cozucu>

Ölçülen aktif darbe süresi $p$ ve NULL süresi $n$ (saat çevrimi cinsinden) ile gösterildiğinde, bir bitin geçerli kabul edilme koşulu şu eşitsizliklerle ifade edilir:

$ C_"minP" <= p <= C_"maxP", quad quad C_"minB" <= p + n <= C_"maxB" $ <eq:kabul>

Bu bağıntıdan, NULL süresi için ölçülen darbe süresine bağlı dinamik bir kabul aralığı ortaya çıkar:

$ C_"minB" - p <= n <= C_"maxB" - p $ <eq:nullsinir>

Dolayısıyla aktif darbe süresi uzadıkça aynı bit içinde NULL bölümüne kalan süre aynı ölçüde daralır; ancak toplam bit süresi her koşulda ARINC-429'un ±%2.5'lik bit süresi toleransından türetilen sınırlarla korunur. Bu mimari, standardın yalnızca $X$ ve $Y$ büyüklüklerini sınırlayan tanımıyla (@eq:xy) tam örtüşmektedir. IP çekirdeğinin birim testleri, sınır değerlerinin tam değerinde kabul edildiğini ve tek bir saat çevrimi dışında kesin biçimde reddedildiğini doğrulamıştır.

@fig:pn, çözücünün kabul bölgesini $(P, N)$ düzleminde görselleştirmektedir. Mavi paralelkenar donanım çözücüsünün etkin kabul bölgesini, koyu renkli bant ise ARINC-429 standardı ile hat alıcı zincirinin fiziksel olarak üretebileceği $(P, N)$ çiftlerini göstermektedir. Karşılaştırma amacıyla çizilen kesikli dikdörtgen, NULL için sabit bir sınır kullanılsaydı oluşacak kabul bölgesidir; bu sabit pencere fiziksel bandı kapsamakla birlikte köşe bölgelerinde toplam bit süresi standart dışı olan hatalı çiftleri de kabul etmektedir. Toplam bit süresi üzerinden yapılan bağlı denetim, bu hatalı bölgeleri tasarım gereği dışarıda bırakır.

#figure(
  image("fig/f08_pulse_null_bolgesi.svg", width: 100%),
  caption: [Aktif darbe–NULL kabul bölgesi (50 MHz). Çözücü kabul bölgesi @eq:kabul'ten, fiziksel zarf ise @eq:pulse ve @eq:null'den elde edilmiştir. Kesikli dikdörtgenle gösterilen sabit NULL penceresi yalnızca karşılaştırma amacıyla eklenmiştir.],
) <fig:pn>

Bir veri paketinin 32. bitinde NULL bölümü doğrudan paketler arası boşlukla birleştiğinden, bu son bitin bitiş anı hat üzerinden doğrudan ayırt edilemez. Çözücü bu durumu gidermek üzere 32. bitin bitiş anını, 32. bitin aktif darbe süresi ile 31. bitin NULL süresinin toplamı olarak kestirir ve sonucu $[C_"minB", C_"maxB"]$ aralığına sınırlar; paketler arası boşluk ölçümü bu kestirilen bitiş anından itibaren başlatılır.

=== Türetilen sınırlar <sec:turetilen>

Paketler arası boşluk eşiği ve anlık bozulma (glitch) filtresi ile gürültü toleransları temel saat çevrimi sınırlarından türetilmektedir (@tab:turetilen). Filtre oranı (0.25) ve gürültü tolerans oranları (0.10) varsayılan tasarım parametreleri olup uygulama üzerinden kullanıcı tarafından değiştirilebilir.

#figure(
  table(
    columns: (auto, 1fr, auto, auto),
    align: (left, left, right, right),
    toprule,
    table.header([*Parametre*], [*Formül*], [*HS*], [*LS 12.5k*]),
    midrule,
    [Paketler arası boşluk eşiği], [$C_"gap" = 4 C_"minB"$], [1852], [14816],
    [Anlık bozulma filtresi], [$max(1, floor(0.25 dot C_"minP"))$], [20], [245],
    [Aktif darbe bozulma toleransı], [$floor(0.10 dot C_"minP")$], [8], [98],
    [NULL bozulma toleransı], [$floor(0.10 dot C_"minN")$], [9], [106],
    [Boşluk anlık bozulma toleransı], [$floor(0.10 dot C_"gap")$], [185], [1481],
    botrule,
  ),
  caption: [Temel zamanlama sınırlarından türetilen boşluk ve anlık bozulma parametreleri (clk, 50 MHz).],
) <tab:turetilen>

Boşluk eşiğinin $4 C_"minB"$ olarak seçilmesi, bit içi NULL süreleriyle gerçek paketler arası boşlukların güvenle ayrıştırılmasını sağlar: @eq:nullsinir uyarınca bir veri paketi içindeki NULL süresi en fazla $C_"maxB" - C_"minP"$ (HS'te $539 - 81 = 458$ clk, yaklaşık 0.9 bit) olabilirken gerçek bir paketler arası boşluk en az dört bit uzunluğundadır ($4 C_"minB" = 1852$ clk).

=== Elektriksel ve mantıksal tutarlılık kontrolleri <sec:kontroller>

Uygulama, her yapılandırma hesabında @tab:kontrol'de özetlenen altı tutarlılık koşulunu otomatik olarak denetler (@fig:s-config). Aktif darbe bölümünde sabit genlik bölgesinin (plato) korunması koşulu, ARINC-429 standart tanımında yükselen rampanın düşen rampa başlamadan tamamlanması, yani $T_(1\/2,"MIN") > T_(r,"MAX")$ gereksinimine karşılık gelir:

$ T_(1\/2,"MIN") - (1 - c_r) t_(r,"MAX") / k - (1 - c_f) t_(f,"MAX") / k > 0 $ <eq:duz>

#figure(
  table(
    columns: (1fr, auto, auto),
    align: (left, left, left),
    toprule,
    table.header([*Tutarlılık koşulu*], [*Matematiksel ifade*], [*HS sonucu*]),
    midrule,
    [Hat alıcısı en zayıf geçerli sinyali algılar], [$V_(1,"MAX") <= A_"MIN"$], [$6.5 <= 6.5$ ✓],
    [Karar eşikleri örtüşmez], [$V_(N,"MAX") < V_(1,"MIN")$], [$4.0 < 5.5$ ✓],
    [Aktif darbede sabit genlik bölgesi (plato) oluşur], [@eq:duz], [$4.75 - 2.5 = 2.25$ µs ✓],
    [Anlık bozulma filtresi geçerli biti bastırmaz], [$C_"GF" < C_"minP"$, $C_"GF" < C_"minN"$], [$20 < 81$, $20 < 94$ ✓],
    [Aktif darbe ve bit süresi sınırları ayrıktır], [en uzun darbe < en kısa bit], [$8.15 < 9.26$ µs ✓],
    [Hat alıcı çıkışı FPGA giriş seviyeleriyle uyumludur], [$"VOH" >= V_"IH"$, $"VOL" <= V_"IL"$], [$2.4 >= 2.0$, $0.4 <= 0.8$ ✓],
    botrule,
  ),
  caption: [Alıcı yapılandırması için otomatik tutarlılık kontrolleri. Varsayılan HS ve LS profillerinin tamamında tüm koşullar sağlanmaktadır.],
) <tab:kontrol>

== Verici (TX) sürelerinin hesabı <sec:tx>

=== Saat çevrimi değerleri

Verici kanalı, nominal bit süresi ve ½ bit süresi değerlerini sistem saati çözünürlüğüne yuvarlayarak donanım sayaç değerlerini oluşturur:

$ C_"bit" = max(2, "round"(T_("bit,NOM") f)), quad C_"pulse" = "round"(T_(1\/2,"NOM") f) \ C_"null" = C_"bit" - C_"pulse", quad C_"gap" = 4 C_"bit" $ <eq:txclk>

50 MHz çalışma noktasında bu değerler HS için bit/darbe/NULL = 500/250/250 clk ve boşluk 2000 clk; LS 12.5 kbps için ise 4000/2000/2000 clk ve boşluk 16000 clk olarak hesaplanır. "Gecikme telafisi" seçeneği etkinleştirildiğinde $C_"pulse"$ değeri nominal $Delta_"drv" + Delta_"thr"$ toplamı kadar kısaltılır; "boşluk güvenlik payı" seçeneğinde ise $C_"gap" = ceil(4 T_"bit" f_"hi")$ alınır.

=== İletim hattındaki darbe süresi

FPGA çıkışı $f_"lo"…f_"hi"$ aralığındaki bir saatle üretildiğinden FPGA pinindeki fiziksel darbe süresi:

$ P_"FPGA" = (C_"pulse" / f_"hi", C_"pulse" / f, C_"pulse" / f_"lo") $ <eq:pfpga>

olarak elde edilir. Diferansiyel hat üzerindeki darbe süresi ise FPGA darbe süresine iki elektriksel kaymanın eklenmesiyle bulunur:

$ P_"line" = P_"FPGA" + Delta_"thr" + Delta_"drv" $ <eq:pline>

Burada $Delta_"thr"$, FPGA çıkış kenarı ile hat sürücü giriş eşiği arasındaki kaymayı gösterir. HI-8597 sürücüsü TX1IN girişini $V_"IL" = 0.3 V_"DD"$ ile $V_"IH" = 0.7 V_"DD"$ eşikleri arasında algılar @hi8597; LVCMOS33 standardı için FPGA çıkış kenar süresi %10–%90 aralığında 3 ns kabul edilir:

$ Delta_"thr" (v) = ((0.5 - v) t_(f,"FPGA") - (v - 0.5) t_(r,"FPGA")) / 0.8 $ <eq:dthr>

Bu ifadeden $v = 0.7$ için −1.5 ns ve $v = 0.3$ için +1.5 ns elde edilir. $Delta_"drv" = t_"phlx" - t_"plhx"$ terimi ise hat sürücünün yükselen ve düşen kenarlar arasındaki yayılım gecikmesi asimetrisini temsil eder; üretici veri sayfası yalnızca 500 ns tipik değer sağladığından asimetri için ±150 ns aralığı varsayılmıştır.

HI-8597 veri sayfasındaki Şekil 2 @hi8597, $t_"plhx"$ gecikmesini TX1IN giriş kenarından $V_"DIFF"$ yükselen geçişinin %10 noktasına, $t_"phlx"$ gecikmesini ise düşen geçişin %10 noktasına (%90 genlik seviyesi) kadar tanımlamaktadır. Dolayısıyla $P_"line"$, iki geçişin %10 noktaları arasındaki süreyi ölçen bir veri sayfası büyüklüğü olup ARINC-429 standart $X$ tanımıyla doğrudan özdeş değildir.

=== ARINC-429 standart tanımına dönüşüm

Doğrusal rampa yaklaşımına göre yükselen rampa %10 noktasından $0.1 T_r$ önce, düşen rampa ise düşen geçişin %10 noktasından (%90 genlik seviyesi) $0.1 T_f$ önce başlamaktadır. @eq:xy tanımıyla birleştirildiğinde:

$ t_(R 0) = t_("on",10) - 0.1 T_r, quad quad t_(F 0) = t_("off",10) - 0.1 T_f $ <eq:tr0>

$ X_"line" = t_(F 0) - t_(R 0) = P_"line" + 0.1 (T_r - T_f) $ <eq:xline>

Aynı hat sürücü entegresinde ve aynı eğim ayarında yükselen ile düşen kenarlar özdeş dahili RC devresinden türetildiğinden, $T_r$ ve $T_f$ parametreleri aynı çalışma koşulundan (eşleşmiş eğim varsayımıyla) alınır; sabit genlik bölgesi analizinde ise en kötü durum olarak en kısa darbe en yavaş eğimle eşleştirilir. Varsayılan HI-8597 profilinde $t_(r,"drv") = t_(f,"drv")$ olduğundan $0.1 (T_r - T_f) = 0$ olur ve $X_"line" = P_"line"$ elde edilir (@tab:tx, @fig:tx).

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
  caption: [Yüksek hız (HS) profilinde hat üzerindeki ½ bit süresi (µs). Düşük hız (LS 12.5 kbps) profilinde $X_"line"$ = 39.8465 / 40 / 40.1535 µs olup standart sınırlar 38–42 µs'dir.],
) <tab:tx>

#figure(
  image("fig/f09_tx_hat.svg", width: 100%),
  caption: [Verici sinyal zinciri: FPGA TX1IN çıkışı ve HI-8597 diferansiyel hat çıkışı (MIN, NOM ve MAX durumları). Dairesel işaretçiler HI-8597'nin %10 ölçüm noktalarını göstermekte, $X_"line"$ ise rampa başlangıçlarından ölçülmektedir.],
) <fig:tx>

=== Eğim seçimi, sabit genlik bölgesi ve verici doğrulaması

HI-8597 entegresinin eğim seçme girişi hedef hız profiline göre belirlenir: $R > 14.5$ kbps için 1.5 µs, aksi durumda 10 µs eğim seçilir @hi8597. Aktif darbe ve NULL bölümlerindeki sabit genlik bölgesi (plato) süreleri rampa başlangıçlarına göre şu şekilde hesaplanır:

$ "Aktif darbe platosu" = X_"line" - T_r = P_"line" - 0.9 T_r - 0.1 T_f \ "NULL platosu" = N_"line" - 0.9 T_f - 0.1 T_r $ <eq:txduz>

En kısa darbe (MIN) durumunda aktif darbe platosu HS için $4.84825 - (0.9 dot 2.5 + 0.1 dot 2.5) = 2.348$ µs, LS için 21.10 µs olarak hesaplanır; bu değerler sinyalin her iki hız modunda da tam diferansiyel genliğe ulaşıp yeniden 0 V seviyesine kararlı biçimde döndüğünü göstermektedir. Varsayılan HS profilinde tüm verici uyumluluk koşulları sağlanmaktadır: FPGA çıkış seviyeleri sürücü giriş eşikleriyle uyumludur ($V_"OH" = 2.4$ V ≥ $V_"IH" = 2.31$ V ve $V_"OL" = 0.4$ V ≤ $V_"IL" = 0.99$ V), bit hızı sapması %0.005 düzeyindedir, hat üzerindeki $Y$ (9.9995–10.0005 µs) ve $X_"line"$ (4.848–5.152 µs) süreleri ARINC-429 toleransları içindedir, paketler arası boşluk ($39.998" µs" >= 4 dot 9.75" µs"$) standardı karşılar ve kenar eğimleri ile $V_"DIFF"$ (9–11 V) değerleri standart sınırları dahilindedir.

// ================================================================== 6 SENARYO
= Test senaryoları ve hata kaynağı tespiti <sec:senaryo>

Platform üzerinde bir test senaryosu, @fig:akis'de özetlenen altı aşamalı süreç izlenerek yürütülür: bileşen profilleri ile test parametreleri tanımlanır, zamanlama sınırları hesaplanıp tutarlılık kontrollerinden geçirilir, oluşturulan yazmaç değerleri IP çekirdeğine yüklenerek geri okuma ile doğrulanır, senaryo hedeflenen test ortamında çalıştırılır ve kayıtlar analiz edilir. Elde edilen bulgular; bileşen profillerinin, sınırların veya test amaçlarının güncellenerek senaryonun yinelemeli biçimde iyileştirilmesine olanak tanır.

== Senaryo parametrelerinin kabul sınırlarına etkisi

@tab:senaryo, referans çalışma noktasından tek bir parametre değiştirildiğinde hesaplanan alıcı yazmaç değerlerinin nasıl değiştiğini ortaya koymaktadır. Sistem saat frekansının iki katına çıkarılması tüm saat çevrimi sınırlarını yaklaşık iki katına taşırken, test toleransı $epsilon$ kabul penceresini simetrik olarak daraltmakta veya genişletmektedir. ½ bit ölçüm referansının değiştirilmesi yalnızca aktif darbe sınırlarını etkilerken, hız profili değişikliği tüm zamanlama parametrelerini baştan belirlemektedir. Buna karşılık saat toleransının ±50 ppm'den ±200 ppm'e çıkarılması ve FPGA giriş standardının değiştirilmesi, 50 MHz çalışma noktasında bir saat çevriminden küçük etki oluşturduğundan tam sayı yazmaç değerlerini değiştirmemektedir.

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
  caption: [Senaryo parametrelerindeki değişimlerin alıcı yazmaç değerlerine etkisi (clk). P: aktif darbe (HIGH/LOW) süresi, B: bit süresi. Tüm satırlarda elektriksel ve mantıksal tutarlılık kontrolleri sağlanmaktadır.],
) <tab:senaryo>

== Temel doğrulama senaryoları

@tab:ornek, geliştirilen platformda yürütülebilen başlıca doğrulama senaryolarını yapılandırma, uyarım ve beklenen sonuçlarıyla birlikte tanımlamaktadır. Sınır senaryolarındaki karar kriterleri, alıcı çözücüsünün sınır değerlerini tam değerinde kabul edip tek bir saat çevrimi dışında kesin biçimde reddetmesine dayanır (@sec:cozucu); gerçek donanım ölçümlerinde hat sürücü ve hat alıcı gecikmelerinin etkisini hesaba katmak amacıyla bit diyagnostik biriminin ölçtüğü süreler esas alınmaktadır.

#block(breakable: false)[
#figure(
  table(
    columns: (auto, 1fr, 1fr, 1fr),
    align: (left, left, left, left),
    toprule,
    table.header([*Senaryo*], [*Yapılandırma*], [*Uyarım*], [*Beklenen sonuç*]),
    midrule,
    [Kabul testi], [Hesaplanan kullanıcı tanımlı sınırlar], [Nominal verici (250/250 clk), veri desenleri], [Tüm paketler kabul edilir; hata kaydı oluşmaz],
    [Darbe alt sınırı], [`min_pulse` = 81], [`PULSE_DUR` = 81 ve 80 clk], [81: kabul; 80: `PULSE_GLITCH`],
    [Darbe üst sınırı], [`max_pulse` = 408], [`PULSE_DUR` = 408 ve 409 clk], [408: kabul; 409: `PULSE_STUCK`],
    [Bit süresi alt sınırı], [`min_bit` = 463], [Darbe + NULL = 463 ve 462 clk], [463: kabul; 462: `BIT_EARLY`],
    [Boşluk ihlali], [Standart], [Paketler arası 2 bit boşluk], [`GAP_VIOLATION`; standart boşlukta alım sürer],
    [Parity denetimi], [Tek (odd) Parity], [Çift (even) Parity'li paket], [`PARITY`; veri paketi reddedilir],
    [Hız uyuşmazlığı], [Alıcı LS], [Verici HS (veya tersi)], [Paket reddedilir; `PULSE_GLITCH` / `PULSE_STUCK`],
    [Hat polaritesi], [Standart], [Hat zorlama HIGH / LOW / NULL], [Alıcı durumu `10` / `01` / `00`; A/B ters bağlantı tespiti],
    [Verici geri okuma], [TX BIT ve karşılaştırıcı etkin], [Sürekli paket gönderimi], [Tüm paketler eşleşir; `WORD_MISMATCH` oluşmaz],
    botrule,
  ),
  caption: [Platformda yürütülen temel doğrulama senaryoları (HS, 50 MHz).],
) <tab:ornek>
]

== Geri döngü testleri <sec:loop>

Geri döngü modunda kartın verici çıkışı doğrudan test edilecek alıcı girişlerine bağlanır; verici geri okuma (TX BIT) kanalı da aynı hattı kart üzerindeki bağımsız hat alıcısı üzerinden izler (@fig:s-loop). Bu mod, IP çekirdeğinin tüm işlevsel ve elektriksel yeteneklerinin harici bir test cihazına gerek kalmadan tek kart üzerinde doğrulanmasını sağlar (@tab:loop). Test sonuçları test, kontrol ve ölçüm düzeyinde hiyerarşik olarak sunulmakta ve düz metin veya JSON formatında dışa aktarılabilmektedir.

#figure(
  table(
    columns: (auto, 1fr),
    align: (left, left),
    toprule,
    table.header([*Test grubu*], [*Doğrulanan özellik*]),
    midrule,
    [Bağlantı, kimlik ve hazırlık], [IP çekirdeği kimliği, sürümü, yetenek bitleri ve saat frekansı; reset, kayıt birimi ve karşılaştırıcı başlangıç durumu],
    [Hat boşta seviyesi], [Boşta konumda tüm alıcıların NULL (`00`) algılaması; ters bağlı alıcı çıkışı tespiti],
    [Hat polaritesi], [Hat seviyesi zorlama (HIGH / LOW / NULL) ile alıcı tepkileri; A/B ters bağlantısı ve kopuk kablo tespiti],
    [Tek veri paketi (HS / LS)], [Paket oluşturucu ve Parity üretimi; verici, geri okuma ve alıcı sayaçları ile karşılaştırıcı tutarlılığı],
    [Veri bütünlüğü (HS / LS)], [Farklı bit desenlerine sahip paketlerin sıra ve içerik kaybı olmadan alınması],
    [Bit zamanlaması (HS / LS)], [Bit diyagnostik ile ölçülen aktif darbe, NULL ve bit sürelerinin kabul aralığında kalması; sürücü-alıcı asimetrisi ve hat gürültüsü],
    [Periyot ve boşluk ölçümü (HS / LS)], [64 bit zaman damgası farklarıyla gönderim periyodu ve paketler arası boşluğun saat çevrimi doğruluğunda ölçülmesi],
    [Art arda gönderim (HS / LS)], [En kısa izinli boşlukla kesintisiz veri akışında kayıpsız ve hatasız alım],
    [HS ↔ LS hız geçişi], [Çalışma anında ardışık hız profili değişimlerinde kesintisiz alım],
    [Hız uyuşmazlığı tespiti], [Uyumsuz hızdaki sinyallerin reddedilmesi ve beklenen hata bayrağının üretilmesi],
    [Parity hatası tespiti], [Çift Parity'li paketin reddedilmesi ve ilgili hata kaydının oluşturulması],
    [Boşluk ihlali tespiti], [2 bit boşlukta `GAP_VIOLATION` üretimi; standart boşluğa dönüldüğünde alımın kendiliğinden toparlanması],
    [Kayıt birimi kontrolleri], [`ENABLE = 0`, `FREEZE` ve `GLOBAL_FREEZE` davranışları ile `DROP_CNT` sayacı],
    [Kullanıcı tanımlı yapılandırma], [Analitik modelle hesaplanan özel sınırlarla veri bütünlüğü ve bit zamanlaması doğrulaması],
    botrule,
  ),
  caption: [Geri döngü doğrulama test kümesi.],
) <tab:loop>

#figure(
  shot("s27_test_loopback"),
  caption: [Test sekmesi geri döngü modu: kanal ve hız seçimi, test listesi ve hiyerarşik sonuç tablosu.],
) <fig:s-loop>

== Bağımsız referans cihazla doğrulama <sec:ballard>

Geri döngü testinde verici ve alıcı aynı kart üzerinde ve ortak sistem saatiyle çalıştığından, her iki yönde aynı yöne doğru oluşan sistematik sapmalar (örneğin ortak saat frekansı hatası) tek başına fark edilemeyebilir. Bu kısıtı aşmak amacıyla uygulama, Ballard BusBox / OmniBusBox gibi bağımsız bir ARINC-429 referans cihazıyla doğrulama modunu desteklemektedir (@fig:s-ballard). Verici ve alıcı yollarının bağımsız olarak sınanması sayesinde bir arızanın verici zincirinden mi yoksa alıcı zincirinden mi kaynaklandığı kesin biçimde ayrıştırılabilmektedir:

- *Kart vericisi → referans alıcısı:* Tek paket ve Label/bit sırası, veri bütünlüğü desenleri, gönderim periyodunun referans cihaz zaman damgasıyla bağımsız doğrulanması, en kısa boşlukla art arda iletim, Parity hatası üretimi ve HS ↔ LS geçişi.
- *Referans vericisi → kart alıcısı:* Tek paket ve Label/bit sırası, veri bütünlüğü desenleri, hat alıcı zincirinin referans sinyale göre aktif darbe süresi sapmasının ölçümü, art arda alım, Parity hatası enjeksiyonu, hız uyuşmazlığı ve HS ↔ LS geçişi.
- *Çift yönlü yük testi:* Verici ve alıcı yollarının eşzamanlı çalışma altında birlikte doğrulanması.

#figure(
  shot("s28_test_ballard"),
  caption: [Test sekmesi bağımsız referans cihazla doğrulama modu.],
) <fig:s-ballard>

== Otonom periyodik test <sec:pcs>

Uzun süreli dayanıklılık ve sistem entegrasyonu testlerinde bilgisayar bağlantısı gerektirmeyen bir doğrulama akışı sağlamak üzere otonom periyodik test modu geliştirilmiştir (@fig:s-pcs). Bu modda seçilen test dizisi, IP çekirdeğinin yanında yer alan komut sıralayıcının (AXIL Studio PCS) program belleğine bir kez yüklenir ve FPGA içinde sürekli olarak yürütülür. Bilgisayar sonradan bağlandığında yalnızca sıralayıcı belleğindeki özet sayaçlar okunur: tamamlanan ve başarılı tur sayıları, test ve kanal bazında hata sayaçları, gözlemlenen en yüksek hat gürültüsü ve ilk hataya ilişkin ayrıntılı kayıt (tur, test, kanal, hata nedeni, beklenen ve ölçülen değer). On beş testten oluşan otonom küme, @tab:loop'de tanımlanan geri döngü test kapsamının tamamını (kimlik ve hat seviyesi denetimlerinden bit zamanlaması, hata enjeksiyonu ve kayıt birimi kontrollerine kadar) bilgisayardan bağımsız biçimde çalıştırır.

#figure(
  shot("s29_test_pcs"),
  caption: [Test sekmesi otonom periyodik test modu: test kümesi seçimi, tur yapılandırması ve donanım sayaçları görünümü.],
) <fig:s-pcs>

== Hata kaynağı tespiti <sec:hatayeri>

Platformun bir hatayı yalnızca bildirmekle yetinmeyip olası fiziksel kaynağını da ayrıştırabilmesi, beş tamamlayıcı gözlem kanalının birlikte değerlendirilmesine dayanmaktadır:

- *Hata bayrağı ve bit konumu:* İhlalin fiziksel/doğrulama türünü ve 32 bitlik veri paketinin hangi bitinde oluştuğunu belirler (@tab:hata).
- *64 bit zaman damgası:* Olayın saat çevrimi çözünürlüğünde (50 MHz'de 20 ns) oluşma anını ve önceki olaylarla zamansal ilişkisini ortaya koyar.
- *Bit diyagnostik kayıtları:* Hatalı bitin ve komşu bitlerin aktif darbe, NULL ve anlık bozulma sürelerini doğrudan sunar.
- *Kanal ve yol ayrımı:* Hatanın hangi alıcı kanalında gözlendiğini, verici geri okuma (TX BIT) sonucunu ve bağımsız referans cihazla yapılan yön ayrımını birleştirir.
- *IP çekirdeği durum denetimi:* Hattın sürekli geçersiz `11` seviyesinde kalması, sinyal yokluğu veya kayıt biriminin devre dışı olması gibi yapısal durumları tespit eder (@fig:s-ip).

@tab:hatayeri, sık karşılaşılan arıza belirtileri için bu gözlemlerden çıkarılan olası hata kaynaklarını sistematik olarak özetlemektedir. Uygulama, başarısız test kontrollerinde benzer çıkarımları kullanıcıya otomatik olarak raporlamaktadır.

#figure(
  table(
    columns: (1fr, 1fr, 1fr),
    align: (left, left, left),
    toprule,
    table.header([*Gözlemlenen belirti*], [*Dayanılan kanıt*], [*Olası hata kaynağı*]),
    midrule,
    [Referans cihazla verici yolunda hata, alıcı yolunda hata yok], [Bağımsız yol ayrımı], [Verici zinciri: FPGA verici mantığı veya hat sürücü entegresi],
    [Referans cihazla alıcı yolunda hata, verici yolunda hata yok], [Bağımsız yol ayrımı, bit diyagnostik], [Alıcı zinciri: hat alıcı entegresi veya FPGA alıcı yapılandırması],
    [Verici geri okumada `WORD_MISMATCH` veya `NO_ECHO`], [Karşılaştırıcı bayrakları ve sayaçlar], [Verici sinyal zinciri veya verici hat bağlantısı],
    [Hat sürekli `11` seviyesinde ve `BUS_FAULT`], [IP çekirdeği durumu, hata bayrağı], [Hat alıcı çıkışının ters bağlanması veya besleme gerilimi eksikliği],
    [Tüm veri bitleri lojik olarak ters alınıyor], [Veri paketi içeriği], [Diferansiyel A/B hatlarının ters bağlanması],
    [Hatta hiç geçiş veya sinyal algılanmıyor], [IP çekirdeği durumu, sayaçlar], [Kopuk kablo, açık devre veya devre dışı verici],
    [Belirli bitlerde `PULSE_GLITCH` veya `BIT_EARLY` ve kısalmış darbe süresi], [Bit numarası, bit diyagnostik], [Hat sürücü kenar eğimi, hat yüklemesi veya alıcı eşik sapması],
    [`NOISE_VIOLATION` ve yüksek anlık bozulma süreleri], [Bit diyagnostik, boşluk gürültü ölçümü], [Elektromanyetik hat gürültüsü veya kablolama/ekranlama sorunu],
    [Zamanlama normal, yalnızca `PARITY` hatası], [Hata bayrağı, veri paketi içeriği], [Veri üreten yazılım katmanı veya hatalı Parity yapılandırması],
    botrule,
  ),
  caption: [Gözlemlenen belirtilere göre olası hata kaynakları ve karar dayanakları.],
) <tab:hatayeri>

// ================================================================== 7 SONUÇLAR
= Bulgular, doğrulama ve yöntemin kısıtları <sec:sonuc>

== Sayısal bulgular ve verici–alıcı uyumu

@tab:register, 50 MHz çalışma noktasında üç standart ARINC-429 hız profili için hesaplanan alıcı yazmaç değerlerini özetlemektedir. Tablo doğrudan analitik hesaplama motorunun çıktılarından üretilmiş olup HS ve LS 12.5 kbps değerleri `a429_presets_pkg.vhd` ile `arinc429_ip.vhd` içindeki donanım ön ayarlarıyla birebir örtüşmektedir.

#let regrow(name, key) = (name, ..("HS", "LS", "LSW").map(p => [#D.at(p).rx_vars.at(key)]))
#figure(
  table(
    columns: (1fr, auto, auto, auto),
    align: (left, right, right, right),
    toprule,
    table.header([*Yazmaç / sınır (clk)*], [*HS*], [*LS 12.5k*], [*LS 12–14.5k*]),
    midrule,
    ..regrow([`min_pulse` (en kısa aktif darbe)], "min_pulse"),
    ..regrow([`max_pulse` (en uzun aktif darbe)], "max_pulse"),
    ..regrow([`min_bit` (en kısa bit)], "min_bit"),
    ..regrow([`max_bit` (en uzun bit)], "max_bit"),
    ..regrow([`glitch_filter_size` (anlık bozulma filtresi)], "glitch_filter_size"),
    ..regrow([`max_pulse_err` (darbe bozulma tol.)], "max_pulse_glitch_error"),
    ..regrow([`max_null_err` (NULL bozulma tol.)], "max_null_glitch_error"),
    ..regrow([`max_gap_err` (boşluk anlık bozulma tol.)], "max_gap_glitch_error"),
    midrule,
    ..regrow([Boşluk eşiği, $4 C_"minB"$], "word_gap_base"),
    ..regrow([En kısa NULL (türetilmiş)], "min_null"),
    ..regrow([En uzun NULL (türetilmiş)], "max_null"),
    botrule,
  ),
  caption: [Üç ARINC-429 hız profili için hesaplanan alıcı yazmaç değerleri (50 MHz, ±50 ppm, $epsilon = 0.05$, HI-8591, LVCMOS33).],
) <tab:register>

Vericinin nominal çalışma noktasında ürettiği süreler (HS için aktif darbe 250 clk, toplam bit 500 clk) alıcı kabul sınırlarının güvenli iç bölgesinde yer almaktadır ($81 <= 250 <= 408$ ve $463 <= 500 <= 539$). @eq:nullsinir uyarınca 250 clk'lik bir darbe süresi için geçerli NULL aralığı $463 - 250 = 213$ ile $539 - 250 = 289$ clk arasında olup vericinin ürettiği 250 clk'lik NULL bu pencerenin merkezine yakındır (@fig:pn'daki üçgen işaretçi). Dolayısıyla geri döngü testleri en kötü durum koşullarında dahi kabul sınırları içinde kalmaktadır.

== Doğrulama yöntemleri <sec:dogrulama>

Geliştirilen analitik modelin, FPGA IP çekirdeğinin, yazılım uygulamasının ve bu raporda sunulan sayısal sonuçların doğruluğu dört bağımsız katmanda teyit edilmiştir:

- *Hesaplama ve dokümantasyon tutarlılığı:* Rapor genelindeki tüm vektörel şekiller, sayısal sonuç tabloları ve @tab:register doğrudan uygulamanın hesaplama motorundan; arayüz ekran görüntüleri ise uygulamanın kendisinden otomatik olarak üretilmiştir.
- *Bağımsız elle doğrulama:* @tab:esik-hs, @tab:gecikme, @tab:pulse, @tab:clk ve @tab:tx'de yer alan tüm ara adımlar analitik denklemler üzerinden elle yeniden hesaplanarak yazılım çıktılarıyla birebir karşılaştırılmıştır.
- *Donanım ön ayarlarıyla eşleşme:* 50 MHz çalışma noktası için elde edilen saat çevrimi sınırlarının, VHDL kaynak kodlarındaki sabit donanım ön ayarlarıyla tam olarak uyuştuğu doğrulanmıştır.
- *Otomatik test ve biçimsel doğrulama:* FPGA IP çekirdeği 20 adet VHDL benzetim testi, AXI4-Lite arayüz testi, sentezlenmiş devre üzerinde geri döngü testi ve 13 adet biçimsel doğrulama kuralı ile; masaüstü uygulaması ise 53 adet otomatik birim ve bütünleştirme testiyle doğrulanmıştır. Ayrıca uygulamanın geri döngü test kümesi, geliştirme aşamasında IP çekirdeğinin RTL modeline karşı çalıştırılarak uçtan uca sınanmıştır.

== Yöntemin kısıtları ve varsayımların değerlendirilmesi <sec:sinirlar>

Geliştirilen model ve doğrulama platformu uygulanırken aşağıdaki fiziksel ve yöntemsel kısıtlar göz önünde bulundurulmalıdır:

- *Baskın eşik sapması ve en kötü durum muhafazakârlığı:* Yüksek hız (HS) profilinde toplam eşik sapması $|E_r| + |E_f|$ 3 µs'yi aşarken hat alıcı yayılım gecikmesi yaklaşık 1 µs mertebesindedir. $P_"min"$ değerinin 1.72 µs gibi düşük bir seviyeye inmesi; en zayıf geçerli genliğin (6.5 V), en yüksek alıcı eşiğinin (6.5 V) ve en yavaş kenar eğiminin (2 µs) aynı anda gerçekleşmesinden kaynaklanmaktadır. Bu birleşim fiziksel olarak mümkün olduğundan kabul sınırlarının bu uç durumu kapsaması zorunludur.
- *Kablo ve kenar basitleştirmeleri:* İletim hattı uzunluğu ve yükleme etkileri ayrıca modellenmeyip standart genlik ve eğim sınırları içinde kapsanmış (V3), geçiş kenarları ise doğrusal rampa olarak yaklaşıklanmıştır (V1).
- *Verici kenar eğimi eşleşmesi:* $X_"line"$ hesabında $T_r$ ve $T_f$ sürelerinin aynı çalışma koşulundan geldiği varsayılmıştır. Yükselen ve düşen kenar eğimlerinin birbirinden bağımsız zıt uçlarda bulunabileceği bir hat sürücü için $X_"line"$ aralığı $plus.minus 0.1 |T_(r,"MAX") - T_(f,"MIN")|$ kadar genişlemektedir; HI-8597 HS profilinde bu bağımsız varsayım altında en kısa $X_"line"$ 4.72 µs'ye düşerek 4.75 µs standart alt sınırının altına inmektedir.
- *Referans cihaz çözünürlüğü:* Kullanılan harici referans cihazın 1 µs zaman damgası çözünürlüğü, saat frekansı yapılandırma hataları gibi büyük sapmaları yakalamak için yeterli olmakla birlikte ppm mertebesindeki osilatör kaymalarını ölçmek için yeterli değildir.
- *Hata kaynağı çıkarımının olasılıksal niteliği ve profil kapsamı:* @tab:hatayeri'de sunulan arıza kaynağı eşleştirmeleri olasılıksal tanı niteliğindedir; kesin kök neden tespiti için şüpheli donanım bileşeninin laboratuvar ölçüm cihazlarıyla ayrıca incelenmesi gerekebilir. Ayrıca uygulamada tanımlı hat sürücü şablonları arasında yalnızca HI-8597 bu çalışma kapsamında üretici veri sayfasıyla doğrulanmış olup HI-8585, HI-8592 ve HS-3182 profilleri doğrulanmamış şablon niteliğindedir.

// ================================================================== 8 DEĞERLENDİRME
= Sonuç ve genel değerlendirme <sec:degerlendirme>

Bu çalışmada, ARINC-429 fiziksel katmanının doğrulama süreçlerinde karşılaşılan ölçüm düzlemi sapması ve arıza kaynağı ayrıştırma problemlerine yönelik bütüncül bir mühendislik çözümü ortaya konulmuştur. Analitik zamanlama modeli, hat alıcısı üzerinden gözlemlenen sayısal darbe sürelerinin standartta tanımlanan hat sürelerinden bileşene bağımlı ve önemli ölçüde farklılaştığını nicel olarak göstermiş; bu sapmanın en kötü durum sınırları kaynaklarıyla birlikte türetilerek doğrudan donanım yazmaçlarına dönüştürülmüştür.

Tasarlanan üreticiden bağımsız FPGA IP çekirdeği, saat çevrimi çözünürlüğünde bit zamanlaması denetimi, 11 ayrı bayrakla hata sınıflandırması, 64 bit zaman damgalı kayıt, bit diyagnostik ölçümü, verici geri okuma ve kontrollü hata enjeksiyonu yeteneklerini tek bir donanım mimarisinde birleştirmektedir. Eşlik eden analiz uygulaması ise bu donanım yeteneklerini izlenebilir sınır hesabı, grafiksel tek bit analizi, beş katmanlı kayıt incelemesi ve üç farklı test ortamıyla (geri döngü, bağımsız referans cihaz ve otonom periyodik test) destekleyerek uçtan uca bir doğrulama ekosistemi oluşturmaktadır.

Geliştirilen yaklaşım; standartlara uygun sinyallerin aşırı dar sınırlarla reddedilmesini ve standart dışı sinyallerin aşırı geniş sınırlarla gözden kaçmasını önlemekte, donanım bileşeni değişikliklerinde yeniden hesaplama maliyetini yalnızca ilgili profilin güncellenmesine indirgemekte ve zaman damgalı, arşivlenebilir kayıt yapısıyla aviyonik test süreçlerinin tekrarlanabilirliğini artırmaktadır. İlerleyen çalışmalarda, doğrulanmamış hat sürücü profillerinin üretici veri sayfalarıyla teyit edilmesi ve doğrusal olmayan RC kablo modellerinin analitik çerçeveye entegre edilmesi hedeflenebilir.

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

= Kullanılan parametrelerin kaynak durumu <ek:kaynak>

#figure(
  table(
    columns: (1fr, auto),
    align: (left, left),
    toprule,
    table.header([*Parametre / tanım*], [*Kaynak niteliği*]),
    midrule,
    [Bit hızları, gerilim seviyeleri, 4 bit boşluk, bipolar RZ kodlama], [Teknik kılavuzlarla doğrulandı @aim-api @aim-tutorial],
    [$Y$ ± %2.5, $X$ ± %5, yükselme/düşme 1.5 ± 0.5 ve 10 ± 5 µs], [Teknik kılavuzla doğrulandı @aim-tutorial],
    [$X$ ve $Y$ ölçüm referansı (rampa başlangıcından rampa başlangıcına)], [Vektör koordinatlarıyla doğrulandı (@tab:koordinat)],
    [HI-8591: $V_(1,"MAX")$ 6.5 V, $V_(N,"MIN")$ 2.5 V, nominal 6.0 / 3.3 V, $t_P$ 600 / 1000 ns, $t_"rr"$ 15 / 50 ns], [Üretici veri sayfası @hi8591],
    [HI-8591: $V_(1,"MIN")$ 5.5 V, $V_(N,"MAX")$ 4.0 V], [Mühendislik varsayımı],
    [HI-8591: $t_P$ ve $t_"rr"$ MIN = 0], [Fiziksel alt sınır],
    [HI-8591 $t_P$'nin "eşik geçiş anı → çıkış %50" yorumu], [Model yorumu],
    [HI-8597: $V_"IL"$/$V_"IH"$, $V_"DIFF"$ 9–11 V, kenar eğimleri, $t_P$ 500 ns tipik], [Üretici veri sayfası @hi8597],
    [HI-8597: $t_P$ MIN 200 / MAX 1000 ns, asimetri ±150 ns, $T_r$–$T_f$ eğim eşleşmesi], [Mühendislik varsayımı],
    [LVCMOS33 eşikleri; FPGA çıkış kenarı 3 ns], [Standart @jesd8c; kenar süresi varsayımı],
    [$epsilon = 0.05$, anlık bozulma tolerans oranları, ±50 ppm], [Tasarım / test tercihi],
    botrule,
  ),
  caption: [Zamanlama analizinde kullanılan parametrelerin kaynak ve doğrulama durumu.],
) <tab:kaynak-durum>

= Tam sayısal sonuçlar <ek:sayisal>

Aşağıdaki tablolar, raporun derlenmesi sırasında doğrudan uygulamanın hesaplama motorundan üretilen `data/sonuclar.json` dosyasından oluşturulmaktadır. Satır adlandırmaları uygulamanın Config sekmesindeki etiketlerle birebir aynı bırakılmıştır; böylece rapordaki herhangi bir ara sonuç uygulama arayüzünde doğrudan eşleştirilebilir.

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
  rows-table(p, "tx_rows", [Verici değerleri, #nm. Saat çevrimleri: aktif darbe #d.tx_clk.pulse, NULL #d.tx_clk.null, bit #d.tx_clk.bit, boşluk #d.tx_clk.gap clk.])
}

= Sonuçların yeniden üretilebilirliği <ek:rev>

Bu raporda sunulan tüm vektörel şekiller, sayısal veri tabloları ve uygulama ekran görüntüleri, proje deposundaki hesaplama motoru ve derleme betiği aracılığıyla deterministik biçimde yeniden üretilebilmektedir. Gerekli Python bağımlılıkları (`tools/elec_doc/requirements.txt`) kurulduktan sonra derleme işlemi repo kök dizininden aşağıdaki komutla gerçekleştirilir (ekran görüntülerinin yeniden üretimi için `PySide6` gereklidir):

```
py tools/elec_doc/build_doc.py --shots
```
