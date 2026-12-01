# Manager Game Tasarim Notlari

Bu belge iki seyi birlikte anlatir:

1. Su anki kodda sistemler gercekte nasil calisiyor
2. Oyunu daha derin, daha karar odakli ve daha gamified hale getirmek icin neler eklenebilir

## 1. Su anki sistemler nasil calisiyor

### 1.1 Futbolcunun gelisimi neye bagli

Su an oyuncu gelisimi agirlikli olarak `5 haftalik dongu + oynama suresi` mantigina bagli.

Kod referansi:
- [player_growth_service.dart](C:/Users/baskc/FlutterProjects/managergame/lib/features/players/domain/services/player_growth_service.dart)

Su anki akisin ozeti:
- Gelisim her hafta degil, sadece `14. hafta` ile baslayan ve sonra her `5 haftada bir` calisan bir dongu ile isleniyor.
- Sistem son `5 hafta` icindeki performans kayitlarina bakiyor.
- Oyuncunun kac mac oynadigi sayiliyor.
- Yasina gore gerekli mac sayisi hesaplaniyor:
  - `18 ve alti`: 5 mac
  - `30 ve ustu`: 15 mac
  - aradaki yaslar: lineer artiyor
- Oyuncu gerekli mac sayisina ulasirsa `CA +1` aliyor.
- Ulasamazsa su an icin ceza yok, sadece gelismiyor.
- Yeni `CA`, `PA` ustune cikamiyor.
- `CA` degisince market value ve reputation da guncelleniyor.

Su anki sisteme gore oyuncu gelisimini belirleyen ana faktorler:
- yas
- son 5 haftada oynadigi mac sayisi
- `PA` tavani

Su an henuz etkili olmayan seyler:
- antrenman kalitesi
- staff kalitesi
- sakatlik durumu
- moral
- form
- oynadigi mevkide dogru kullanilma
- bireysel gelisim kararlari

### 1.2 Oyunu oynayan kisinin para kazanmasi neye bagli

Oyuncunun parasi su an cok dar bir loop ile artiyor.

Kod referanslari:
- [transfer_engine.dart](C:/Users/baskc/FlutterProjects/managergame/lib/features/transfers/domain/services/transfer_engine.dart)
- [user_agent_provider.dart](C:/Users/baskc/FlutterProjects/managergame/lib/features/agents/providers/user_agent_provider.dart)
- [simulation_service.dart](C:/Users/baskc/FlutterProjects/managergame/lib/features/simulation/domain/services/simulation_service.dart)

Su anki para akisi:
- Menajer bir oyuncuyla aktif kontrata sahipse
- O oyuncu transfer oldugunda
- Transfer ucreti uzerinden `feePercentage` kadar komisyon aliyor
- Varsayilan kontrat yuzdesi genelde `%10`

Bu para kazanma mantiginin sonucu:
- Ana para kaynagi transfer
- Oyuncu alip elde tutmak degil, transfer olmasi daha degerli
- Oyuncu satilmadigi surece menajer ekonomisi fazla akmiyor

Para cikan taraf:
- Staff haftalik masrafi var
- Her hafta simulation sirasinda toplam staff maliyeti bakiyeden dusuluyor

Su an para kazanma tarafinda eksik olanlar:
- sponsorluk
- bonus odemeleri
- sezon sonu odulleri
- scout basarisi primi
- basina servis edilen haberlerden gelir
- oyuncu kontrat yenileme komisyonu
- imaj/marka geliri

### 1.3 Oyuncu kapasitesi neye bagli

Kod referansi:
- [user_agent_provider.dart](C:/Users/baskc/FlutterProjects/managergame/lib/features/agents/providers/user_agent_provider.dart)

Su an kapasite tamamen `level`'a bagli.

Formul:
- `Level 1` -> kapasite `2`
- `Level 60` -> kapasite `20`
- Arada lineer artiyor

Yani mevcut sistemde:
- daha fazla oyuncu tasimak icin level artmali
- level artisinin dogal bir ekonomi/gameplay loop'u henuz yok
- `levelUp()` su an daha cok debug mantiginda duruyor

### 1.4 Reputation neye bagli

Oyuncu tarafinda:
- Oyuncunun reputation'i pratikte `CA` ile birlikte gidiyor
- Gelisim olunca reputation da artiyor

Menajer tarafinda:
- Kodda menajer reputation'i negotiation minigame icinde kullaniliyor
- Ama reputation'in sezon icinde nasil arttigi veya azaldigi su an belirgin bir progression loop'a bagli degil

### 1.5 Scout / Journalist / Physio su an ne yapiyor

Kod referanslari:
- [office_staff.dart](C:/Users/baskc/FlutterProjects/managergame/lib/features/office/domain/entities/office_staff.dart)
- [contracts_page.dart](C:/Users/baskc/FlutterProjects/managergame/lib/features/contracts/presentation/pages/contracts_page.dart)
- [simulation_service.dart](C:/Users/baskc/FlutterProjects/managergame/lib/features/simulation/domain/services/simulation_service.dart)

Su anki durum:
- Bu staff tipleri oyunda alinabiliyor
- Haftalik maliyet uretiyorlar
- Ama sistemsel etkileri henuz neredeyse yok

Yani bugunku durumda:
- Scout: maliyet var, anlamli etkisi yok
- Journalist/Gazete: maliyet var, anlamli etkisi yok
- Physio/Medical: maliyet var, anlamli etkisi yok

Bu iyi bir firsat, cunku bunlari oyunun ana strateji katmanina cevirebiliriz.

## 2. Su anki sistemde ana eksikler

En kritik eksikler:
- Oyuncu gelisimi fazla tek boyutlu
- Para akisi fazla transfer odakli
- Level/capacity tarafinda uzun vadeli progression zayif
- Staff var ama etki yok
- Menajer sezon icinde yeterince karar vermiyor
- Kararlarin trade-off'u az

Bu yuzden oyunun loop'u bir yerden sonra su riski tasiyor:
- Oyuncu kadro tarar
- teklif yapar
- transfer bekler
- bazen staff alir
- ama sezon boyunca "ben neyi neden seciyorum" hissi yeterince guclu olmaz

## 3. Oyunu nasil daha iyi gamify ederiz

Ana prensip:
- Oyuncuya surekli karar verdir
- Her karar bir seyi iyilestirsin, baska bir seyi zayiflatsin
- Kisa vadeli kazanc ile uzun vadeli yatirim arasinda secim yaptir
- Staff ve ofis yatirimlarini gercek strateji aracina cevir

### 3.1 Sezon ici karar katmanlari

Her hafta ya da her 2 haftada bir oyuncuya karar anlari cikarilabilir.

Ornek karar tipleri:

- Oyuncu gelisim karari
  - Genc bir oyuncu icin:
    - `ilk 11 zorla oynat`
    - `rotasyonda gelistir`
    - `kisa vadede kirala`
  - Trade-off:
    - ilk 11 oynarsa hizli gelisir ama takim sonucu zarar gorebilir
    - rotasyonda guvenli gider ama gelisim yavaslar
    - kiralik gelisim verir ama komisyon ve kontrol azalabilir

- Transfer pozisyonlama karari
  - Bir oyuncu icin:
    - `simdi sat`
    - `1 sezon daha beklet`
    - `sozlesme yenile ve fiyat yukselmesini bekle`
  - Trade-off:
    - simdi satarsan garanti para
    - beklersen value artabilir ama formsuzluk/sakatlik riski var
    - yenilersen komisyon gec gelir ama uzun vadeli yuksek kazanc olabilir

- Itibar karari
  - Yuksek profil oyuncuyla sert pazarlik mi, kolay anlasma mi
  - Trade-off:
    - sert pazarlik daha yuksek komisyon verebilir
    - kolay anlasma daha dusuk kar ama reputation artisi saglayabilir

- Risk karari
  - Sakatliktan donen genci hemen piyasaya surmek mi
  - Biraz daha medikal programda tutmak mi
  - Trade-off:
    - erken oynatmak hizli deger artisina yol acabilir
    - ama yeniden sakatlik riski olur

### 3.2 Surekli oyuncu hikayesi yaratmak

Her oyuncu sadece bir asset degil, bir mini-proje olmali.

Ornek oyuncu state'leri:
- wonderkid
- discipline sorunu olan yetenek
- sakatliga acik yildiz
- medya sevdigi genc
- buyuk kulube hazir degil ama potansiyelli oyuncu

Bunlar gameplay'e su sekilde baglanabilir:
- Wonderkid: gelisim hizli ama medya baskisi yuksek
- Problemli oyuncu: cok para kazandirabilir ama moral/istikrar karari ister
- Sakatliga acik oyuncu: medikal staff onem kazanir
- Medya oyuncusu: journalist ekibin varsa daha iyi sponsor/reputation getirir

## 4. Trade-off sistemleri icin guclu oneriler

### 4.1 Gelisim vs Sonuc

Karar:
- Genc oyuncuyu cok oynatmak

Artisi:
- CA gelisimi
- market value artisi
- gelecekte daha buyuk transfer

Eksisi:
- takim sonuclari dusebilir
- oyuncu formsuz kalabilir
- fazla yuk binerse sakatlik riski artar

### 4.2 Para vs Reputation

Karar:
- kulube agresif komisyon dayatmak

Artisi:
- daha cok gelir

Eksisi:
- oyuncu seni acgozlu bulabilir
- kulup iliskileri bozulabilir
- medya negatif haber yapabilir

### 4.3 Kisa vade vs Uzun vade

Karar:
- 19 yasinda bir oyuncuyu 8M'ye satmak mi
- 2 sezon daha bekletmek mi

Artisi:
- hemen satarsan guvenli gelir
- beklersen 20M olabilir

Eksisi:
- sakatlik
- formsuzluk
- transfer piyasasinin sogumasi
- oyuncunun mutsuz olup kontrat sorunu cikarmasi

### 4.4 Kapasite vs Kalite

Karar:
- Cok sayida orta kalite oyuncu mu
- Az ama yuksek potansiyelli oyuncu mu

Artisi:
- genis portfoy daha stabil gelir
- elit portfoy daha buyuk patlama getirir

Eksisi:
- genis portfoy yonetim ister
- elit portfoy sakatlik/transfer riski tasir

## 5. Staff sistemini nasil derinlestirebiliriz

### 5.1 Scout personeli ne yapsin

Scout sistemi oyunun en guclu "bilgi avantaji" katmani olabilir.

Oneriler:
- Daha cok scout -> daha fazla oyuncu raporu
- Daha yuksek seviye scout -> daha dogru `PA`, sakatlik riski, gelisim hizi tahmini
- Scout uzmanliklari olsun:
  - youth scout
  - domestic scout
  - international scout
  - bargain/value scout
- Scout zamani harcanan bir kaynak olsun:
  - `2 hafta izle`
  - `1 ay rapor topla`
  - `canli maca gonder`

Trade-off:
- hizli rapor ucuz ama eksik bilgi
- detayli rapor pahali ama dogru karar

Ek guzel fikirler:
- Gizli ozellikler sadece scout ile acilsin
  - professionalism
  - injury proneness
  - big match temperament
  - consistency
- Scout "false positive" ve "false negative" uretebilsin
  - kotu scout bazen oyuncuyu abartir
  - bazen de buyuk yetenegi kacirir

### 5.2 Medical / Physio staff ne yapsin

Bu ekip sadece sakatlik suresini azaltmakla sinirli kalmamali.

Oneriler:
- Sakatlik riskini dusursun
- Sakatliktan donus suresini kisaltsin
- Oyuncu yorgunlugunu yonetsin
- "oynamaya hazir ama riskli" uyarilari versin
- Genc oyuncularin yuklenme toleransini etkilesin

Karar mekanikleri:
- Oyuncuyu riskli sekilde erkenden dondur
  - sezonluk kazanc gelebilir
  - ama nuks sakatlik riski artar
- Tam iyilesme bekle
  - guvenli
  - ama market value artisi gecikir

Ek sistemler:
- Soft injury / hidden fatigue
- Micro injury
- Overtraining riski
- Medical report quality

Boylece medikal ekip, gelisim sistemiyle direkt baglanmis olur.

### 5.3 Gazete / Journalist / Media staff ne yapsin

Bu ekip oyun kimligini cok zenginlestirebilir.

Oneriler:
- Menajer ve oyuncular icin medya gorunurlugu yaratsin
- Gazete kadron iyiyse:
  - oyuncu hype'i artar
  - transfer pazarligi kolaylasir
  - sponsor ve ilgi dogar
  - oyuncunun market value'suna yumusak bonus gelir
- Ama fazla hype olursa:
  - beklenti artar
  - formsuzlukta daha sert dusus olur
  - oyuncu ego kazanabilir

Medya karar ornekleri:
- Oyuncuyu "gelecegin yildizi" diye one cikar
- Oyuncuyu sessizce gelistir, baskidan koru
- Transfer once leak yap
- Transferi gizli tut

Trade-off:
- hype kisa vadede value artirir
- fazla hype oyuncuyu dengesizlestirebilir

Ek guzel sistem:
- Haftalik medya hikayeleri
- "Scout report leaked"
- "Wonderkid unhappy with lack of minutes"
- "Club monitoring your client"

Bu hikayeler oyuncuya karar vermek icin guzel bahane olur.

## 6. Menajer ekonomisini nasil zenginlestiririz

Su an ekonomi cok buyuk olcude transfer komisyonuna bagli. Bunu genisletmek iyi olur.

Yeni gelir kaynaklari:
- oyuncu kontrat yenileme primi
- imza parasi komisyonu
- kiralik anlasma komisyonu
- performans bonusu payi
- sponsor geliri
- medya gorunurluk geliri
- sezon sonu agency rank odulu
- "scout discovery bonus"

Yeni gider kaynaklari:
- staff maaslari
- scout mission masrafi
- medikal program masrafi
- medya kampanyasi masrafi
- oyuncu krizi yonetimi masrafi

Bu ne saglar:
- oyuncu sadece transfer beklemez
- agency bir operasyon gibi hissettirir

## 7. Capacity sistemini nasil daha anlamli yapariz

Su an kapasite sadece level'e bagli. Bu yeterli ama daha ilginc hale getirilebilir.

Oneriler:
- Temel kapasite yine level'dan gelsin
- Ama staff/ofis yatirimi kapasiteye bonus verebilsin
- Oyuncular da "attention cost" tuketsin

Ornek:
- normal oyuncu = 1 slot
- wonderkid = 2 slot
- problemli oyuncu = 2 slot
- superstar = 3 slot

Buna gore karar:
- daha fazla ortalama oyuncu mu
- daha az ama yuksek potansiyelli premium oyuncu mu

Bu sistem cok iyi trade-off uretir.

## 8. Sezon ici karar eventleri icin ornek havuz

Asagidaki eventler haftalik veya iki haftalik gelebilir:

- "Genc oyuncu daha fazla sure istiyor"
  - oynat
  - kirala
  - sabretmesini iste

- "Buyuk kulup oyuncunu izliyor"
  - medya ile sisir
  - sessiz kal
  - kontrat uzat

- "Oyuncu kucuk sakatlikla donmek istiyor"
  - hemen oynat
  - 1 hafta beklet
  - medikal programa al

- "Scout raporunda yuksek potansiyelli ama dengesiz oyuncu bulundu"
  - hemen teklif
  - uzun gozlem
  - pas gec

- "Medya bir oyuncunu mansete tasimak istiyor"
  - izin ver
  - kontrollu izin ver
  - reddet

## 9. Onerdigim ana gameplay loop

En saglam loop su olabilir:

1. Scout bilgi toplar
2. Sen oyuncu secersin
3. Oyuncuyla iliski ve kontrat yonetirsin
4. Oynama/kiralama/medikal/medya kararlarini verirsin
5. Oyuncu gelisir ya da zarar gorur
6. Degeri ve ilgisi degisir
7. Transfer zamani gelir
8. Pazarlik yaparsin
9. Komisyon kazanirsin
10. O parayi staff ve kapasiteye geri yatirirsin

Bu loop'un gucu sununla artar:
- Her staff tipi bilgi veya kontrol avantaji vermeli
- Her oyuncu farkli bir risk profiline sahip olmali
- Kisa vadeli para ile uzun vadeli gelisim arasinda secim olmali

## 10. Pratik uygulama onceligi

Bence bu sirayla gitmek en mantiklisi:

### Faz 1
- Scout'a oyuncu rapor kalitesi ve gizli ozellik acma sistemi
- Medical staff'a sakatlik riski ve donus hizi etkisi
- Journalist'e hype / value / reputation etkisi

### Faz 2
- Sezon ici karar eventleri
- Oyuncu moral ve beklenti sistemi
- Kiralik gelisim sistemi

### Faz 3
- Sponsor / medya / marka ekonomisi
- Oyuncu attention cost ve gelismis capacity sistemi
- Staff uzmanlik agaci

## 11. Kisa sonuc

Su an oyunda:
- Oyuncu gelisimi var ama sade
- Para loop'u var ama cok dar
- Capacity mantigi var ama level disinda derinligi az
- Staff sistemi var ama etkisi daha dogmamis

Guclu bir sonraki adim:
- season boyunca karar verdigin
- her karar bir sey kazandirip bir sey kaybettirdigi
- scout / medical / journalist ekibinin o kararlarin sonucunu degistirdigi

bir menajerlik oyunu yaratmak.

Bu kurulursa oyun sadece "oyuncu bul-sat" degil, gercekten "agency yonet" hissine doner.
