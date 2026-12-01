# Kalan Degisiklikler

Bu dosya, su an oyunda yaptigimiz son degisikliklerden sonra sistemin geri kalaninda neleri tamamlamamiz gerektigini ve bunlarin nasil kurulmasi gerektigini anlatir.

Odak noktalari:
- oyuncu gelisim sistemi
- haftalik decision sistemi
- oyuncu ve kulup ile iliski sistemi
- bu sistemlerin birbirine nasil baglanacagi

## 1. Su an nerede duruyoruz

### 1.1 Oyuncu gelisimi

Su an:
- gelisim artik sabit `14. hafta` mantiginda degil
- her hafta kontrol ediliyor
- oyuncunun son donemde oynayip oynamadigina bakiliyor
- genc oyuncular daha kisa periyotta tepki veriyor
- yasli oyuncular daha gec ve daha yavas gelisiyor

Ama henuz eksik olanlar:
- oyuncu hic oynamazsa dusus/stagnasyon cezasinin derinlestirilmesi
- form, rating, gol/asist gibi performans kalitesinin growth'e etkisi
- sakatlik/yorgunluk etkisi
- mevkide dogru kullanilmanin growth bonusu
- karar sisteminin growth'e daha kalici etkileri

### 1.2 Haftalik decision sistemi

Su an:
- her hafta `69%` olasilikla bir decision cikabiliyor
- bu decisionlar para, reputation, level, player CA ve relationship skorlarini etkileyebiliyor
- UI olarak popup sorular geliyor

Ama henuz eksik olanlar:
- ayni tur decisionlar fazla tekrar edebilir
- kararlarin sezon boyu hafizasi yok
- oyuncunun onceki kararlarina gore yeni event dallanmasi yok
- “karari verdim ve bitti” seviyesinde, zincir event yok

### 1.3 Relationship sistemi

Su an:
- veritabaninda `relationships` tablosu var
- decision sistemi `Agent -> Player` ve `Agent -> Club` score guncelleyebiliyor

Ama henuz eksik olanlar:
- dusuk iliski skorunun gercek gameplay cezasi yok
- yuksek iliski skorunun gercek gameplay odulu yok
- transfer pazarligi ve kontrat feshi ile baglantisi yok

Bu kisim oyunun bir sonraki en onemli adimi.

## 2. Iliski sistemi nasil tamamlanmali

Bu sistemin en guclu hali su olur:

### 2.1 Oyuncu ile iliski

Skor araligi:
- `0 - 100`

Yorumlama:
- `80+`: cok guclu bag
- `60-79`: iyi iliski
- `40-59`: normal
- `20-39`: zayif
- `0-19`: kritik

Gameplay etkileri:
- yuksek iliski
  - oyuncu tekliflerinde daha sabirli olur
  - kontrat yenilemeye daha acik olur
  - sponsorluk / medya kararlarinda tepki daha yumusak olur
  - seninle kalma olasiligi artar
- dusuk iliski
  - kontrat fesih riski
  - bonus talebi artisi
  - daha cabuk mutsuzluk
  - menajer degistirme olasiligi

Teknik kurulum:
- `weekly_decision_provider.dart` etkileri zaten score degistiriyor
- bunun ustune bir `relationship rule evaluator` lazim
- bu evaluator her hafta simulation sonunda calisabilir

Kurulum mantigi:
1. `Agent -> Player` iliskisini cek
2. skor kritik esigin altindaysa risk event olustur
3. rastgele degil, kontrollu olasilikla:
   - uyarı
   - bonus istegi
   - kontrat uzatma baskisi
   - fesih tehdidi
4. skor cok dusuk kalirsa oyuncunun agent'i `null` olabilir veya rakip agent'e gecebilir

### 2.2 Kulup ile iliski

Skor araligi yine `0-100`.

Gameplay etkileri:
- yuksek iliski
  - kulup senin oyuncunla daha rahat gorusur
  - teklif kabul esigi biraz duser
  - kiralik / kontrat pazarligi daha yumusak olur
- dusuk iliski
  - tekliflere daha cabuk red
  - transfer fee beklentisi artar
  - kulup seninle masaya gelmek istemez

Teknik kurulum:
- `TransferEngine.evaluateOffers()` icinde kulup iliski skoru okunabilir
- `minimumFee` kontrolune iliski modifier eklenebilir

Ornek:
- iliski yuksekse kulup `minimumFee * 0.95`
- iliski dusukse kulup `minimumFee * 1.10`

Bu sayede relationship sistemi dogrudan transfer ekonomisine baglanmis olur.

## 3. Decision sistemi nasil buyutulmeli

Su anki decision yapisi iyi bir iskelet. Ama bunu oyunun omurgasi yapmak icin 4 seyi eklemek lazim.

### 3.1 Decision kategorileri

Kararlari kategorilere ayir:
- finance
- player_development
- player_relationship
- club_relationship
- reputation
- risk_management

Bu ne saglar:
- ayni tip sorular ust uste gelmez
- haftalik eventler daha dengeli dagilir

### 3.2 Karar hafizasi

Oyuncu bir karari verdikten sonra oyun onu hatirlamali.

Bunun icin yeni bir tablo onerisi:
- `weekly_decision_history`

Alanlar:
- id
- season
- week
- decision_type
- option_chosen
- player_id nullable
- club_id nullable
- balance_delta
- reputation_delta
- relationship_delta

Bu tablo sayesinde:
- hangi kararlar tekrar etti gorulur
- zincir eventler acilir
- ayni oyuncu icin devam hikayesi yazilir

### 3.3 Follow-up event sistemi

En onemli eksik bu.

Ornek:
- 1. hafta: oyuncuyu reklam kampanyasina soktun
- 3. hafta: oyuncu yorgun ama daha populer
- 6. hafta: buyuk kulup ilgisi dogdu

Bu tarz zincir kararlar oyunu cok daha canli yapar.

Kurulum:
- decision history tablosundan son secimler cekilir
- belirli patternler yeni event olusturur

### 3.4 Sezon evrelerine gore event havuzu

Eventler sezonun her yerinde ayni olmamali.

Ornek:
- sezon basi:
  - kamp, imaj, portfoy planlama
- transfer donemi:
  - sponsor, leak, pazarlik, medya baskisi
- sezon ortasi:
  - performans bonusu, dakika memnuniyetsizligi
- sezon sonu:
  - odul, bonus, yeni agency planlari

## 4. Oyuncu gelisimi nasil daha iyi kurulmalı

Su an recency mantigi dogru yone gitti. Simdi bunu zenginlestirmek gerek.

### 4.1 Match count degil quality of minutes

Su an sadece oynadi mi oynanmadi mi mantigi agir basiyor.

Eklenmesi gerekenler:
- ortalama rating etkisi
- gol/asist bonusu
- genc oyuncularda sadece dakika almak bile bonus
- yasli oyuncularda dusuk rating varsa gelisim yerine regression

Formul mantigi:
- base growth by age
- recency modifier
- minutes modifier
- performance modifier
- morale/relationship modifier

### 4.2 Non-playing penalty

Hic oynamayan oyuncular icin:
- gencse gelisim yavaslar
- prime oyuncuysa stagnasyon
- yasliysa hafif gerileme olabilir

Bu sistem kararlarin agirligini artirir:
- oyuncuyu oynatmak mi
- kiralamak mi
- satmak mi

### 4.3 Decision etkilerini gecici ve kalici ayir

Su an decision CA'ya direkt ufak etki veriyor.

Bunu ikiye ayirmak daha iyi:
- anlik etki
  - bu hafta +0.05
- modifier etkisi
  - sonraki 4 hafta growth multiplier +10%

Bunun icin yeni bir tablo daha iyi olur:
- `player_growth_modifiers`

Alanlar:
- player_id
- modifier_type
- value
- expires_week

Ornek:
- media_fatigue = -0.08
- motivation_boost = +0.12
- overplayed = -0.10

## 5. Menajer para / level / reputation sistemi nasil derinlesmeli

Su an:
- para transfer komisyonundan geliyor
- level manuel/dolayli
- reputation var ama sistemin merkezinde degil

Bunu duzgun progression'a cevirmek lazim.

### 5.1 Level kazanimi

Level sadece debug gibi artmamali.

Onun yerine:
- `agency xp` mantigi getir

XP kaynaklari:
- basarili transfer
- yuksek karli transfer
- yuksek potansiyelli oyuncu bulma
- oyuncu gelistirip buyuk kulube satma
- olumlu decision sonuclari

Sonra:
- belirli XP esiginde level atla
- capacity otomatik artsin

Bu durumda `level` artik oyunun dogal sonucu olur.

### 5.2 Reputation etkisi

Reputation su alanlara baglanmali:
- oyuncunun seninle anlasma istegi
- kulubun seni ciddiye alma seviyesi
- sponsor / medya event kalitesi
- yuksek profilli oyuncularin seni secmesi

Kararlarin etkisi:
- daha etik, oyuncu odakli secimler -> yavas ama saglam reputation
- daha agresif para odakli secimler -> kisa vadeli gelir ama reputation riski

### 5.3 Para sistemi

Yeni gelir kaynaklari ileride eklenebilir ama simdilik decision sistemi bunlari “hikaye uzerinden” temsil ediyor.

Ileride teknik olarak eklenebilecek kaynaklar:
- end-of-season bonus
- sponsor payout
- player milestone payout
- club service fee
- loyalty contract bonus

## 6. Hangi dosyalarda ne yapilmali

### 6.1 Relationship kurallari

Yeni servis onerisi:
- `lib/features/relationships/domain/services/relationship_rule_service.dart`

Sorumlulugu:
- dusuk iliski risklerini hesapla
- kontrat feshi ihtimali uret
- kulup pazarligi modifier'i hesapla

### 6.2 Decision history

Yeni tablo:
- `lib/features/decisions/data/datasources/tables/weekly_decision_history_table.dart`

Sonra:
- `app_database.dart` icine eklenmeli
- repository/service yazilmali

### 6.3 Growth modifier sistemi

Yeni tablo:
- `lib/features/players/data/datasources/tables/player_growth_modifiers_table.dart`

Sonra:
- growth service bu kayitlari okuyup growth hesaplamasina katsayi olarak katmali

### 6.4 Transfer engine entegrasyonu

Dosya:
- [transfer_engine.dart](C:/Users/baskc/FlutterProjects/managergame/lib/features/transfers/domain/services/transfer_engine.dart)

Burada eklenmesi gerekenler:
- club relationship modifier
- player relationship modifier
- menajer reputation modifier

Kullanilacak yerler:
- offer kabul esigi
- teklif olusturma istegi
- kontrat feshi / oyuncunun gitmek istemesi

## 7. Uygulama sirasi

Bence en saglam sira bu:

1. Relationship rule service
2. Decision history tablosu
3. Growth modifier sistemi
4. Transfer engine'e relationship/reputation modifier'lari
5. Oyuncu tarafinda fesih / agent degistirme eventleri

Sebep:
- once veriyi ve kurali oturturuz
- sonra o veri oyunu etkilemeye baslar

## 8. Kisa sonuc

Su an elimizde iyi bir temel var:
- haftalik growth recency mantigi
- haftalik decision sistemi
- relationship skor modeli

Ama bunlarin tam guclu hale gelmesi icin:
- iliski skorunun sonuca baglanmasi
- decisionlarin hafiza kazanmasi
- growth uzerinde gecici modifier katmanlari
- level ve reputation'in sistem genelinde agirlik kazanmasi

gerekiyor.

Bu katmanlar tamamlaninca oyun:
- sadece transfer odakli degil
- agency yonetimi odakli
- secimlerin gercekten bedeli olan
- uzun vadeli hikaye uretebilen

bir sisteme donusur.
