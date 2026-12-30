# Kıyı kurulum ve ilk kullanım

Kıyı, kyrerdm tarafından geliştirilen GPL-3.0 lisanslı bir Boring Notch fork’udur.
Kaynak kodu: https://github.com/kyrerdm/Kiyi

## 1. Uygunluk

- macOS 14 veya üzeri gerekir. Apple menüsü → Bu Mac Hakkında’dan sürümünü kontrol et.
- Universal paket hem Apple Silicon hem Intel kodu içerir. Intel/macOS 14–26 üzerinde fiziksel doğrulama henüz yapılmadı; esas test ortamı macOS 27.2’dir.
- Hazır uygulamayı kullanmak için Xcode, Git veya Homebrew gerekmez.
- Müzik için öncelikli test edilen uygulama Spotify masaüstüdür.
- Başka notch uygulamalarını ve Dock tıklamasını değiştiren araçları kapat.

## 2. Dosyayı yükle

DMG’yi açıp Kıyı.app’i Applications kısayoluna sürükle. DMG’yi çıkar ve Uygulamalar’dan Kıyı’yı aç. ZIP paylaşıldıysa açılan payload klasöründeki Kıyı.app’i Uygulamalar’a taşı. İndirilenler veya DMG içinden kalıcı olarak çalıştırma; izinler kurulu konuma verilmelidir.

İstersen dağıtım klasöründeki SHA256SUMS.txt ile indirilen dosyanın SHA-256 değerini karşılaştır. Bu kontrol dosya bozulmasını gösterir; yayıncının kimliğini doğrulayan Apple imzasının yerine geçmez.

**Bu sürüm Developer ID imzalı veya Apple noter onaylı değildir.** macOS geliştiriciyi doğrulayamayabilir. Yalnız kaynağına güvendiğin pakette, açmayı denedikten sonra Sistem Ayarları → Gizlilik ve Güvenlik → Yine de Aç seçeneğini kullan. Apple rehberi: https://support.apple.com/en-us/102445

Gatekeeper/SIP’i kapatman veya Terminal’de güvenlik engelini kaldıran komutlar çalıştırman gerekmez. Ad-hoc imza her derlemenin koduna bağlıdır. macOS güncelleme sonrasında bazı izinleri yeniden isteyebilir. Aynı Developer ID ekibi ve uygulama kimliğiyle imzalanan sürümler için macOS aynı uygulama kimliğini tanıyabilir. Yönetilen/kurumsal Mac bu kurulumu engelleyebilir; kurum politikasını aşmaya çalışma.

## 3. İzinler

Menü çubuğundaki Kıyı simgesi → Ayarlar. macOS sürümüne göre izin bölümünün adı farklı olabilir.

| Özellik | Gerekli erişim |
| --- | --- |
| Gelgit Dock küçültme/geri getirme | Gizlilik ve Güvenlik → Erişilebilirlik; yeni sürümlerde Aygıt Denetimi ve Veri Erişimi |
| Ses/parlaklık tuşlarını adada gösterme, Spotify beğeni | Aynı Erişilebilirlik/Aygıt Denetimi izni |
| Spotify/Music parça ve oynatma denetimi | Sorulduğunda Otomasyon → Spotify/Music |
| Kamera aynası | İsteğe bağlı Kamera |
| Takvim içeriği | İsteğe bağlı Takvim |

Erişilebilirlik geniş bir uygulama denetimi yetkisidir; yalnız bu özellikleri istiyorsan aç. İzin penceresinden **Uygulamalar/Kıyı.app** dosyasını seç. Mac parola/Touch ID isterse kendin onayla. Uygulama izinleri otomatik veremez. Gerekirse Kıyı menüsünden çıkıp tekrar aç. Gelgit sayfasında “Gelgit hazır” görünmeli. Yardımcıya ayrıca bir dosya yolu kurman gerekmez; XPC hizmeti uygulamanın içindedir.

## 4. İlk kontrol

1. Ayarlar → Davranış bölümünden Türkçe, English veya Deutsch seç; menüyü tekrar açıp dili kontrol et.
2. Boyut/şeffaflığı değiştir; ayarları kapatıp aç, değerin korunduğunu gör.
3. Spotify’da şarkı çal. Adanın üzerine gel; duraklat/oynat ve beğeni/geri almayı dene. Spotify yeniden açılınca da dene.
4. Fiziksel ses/parlaklık tuşlarına bas; kısa göstergeyi kontrol et. Bazı harici ekran/ses aygıtlarında seviye değiştirilemez.
5. Gelgit’i aç. Normal pencereli Finder/Chrome öndeyken kendi Dock simgesine tıkla; küçülmeli. Bir kez daha tıkla; geri gelmeli. Tam ekran, modal pencere, sağ tık ve simge sürükleme aynı davranışı hedeflemez.
6. Kilit ekranında kartı etkinleştir. Hazır olduğunda kendin kilitle; müzik kontrollerini dene. Duraklatınca ayarlanan süre sonra kart gizlenmeli. Ekranı açık tutma seçeneği güç tüketimini artırabilir; yalnız müzik çalarken uygulanır, güvenlik kilidini kaldırmaz.
7. Dosya rafına önemsiz bir test dosyası bırak; AirDrop paylaşımını istersen kendi cihazınla dene. Dosyalarını silmez veya otomatik olarak başka birine göndermez.

AirPods göstergesi bağlı cihazın macOS tarafından bildirilen verilerine bağlıdır; kutu pili her zaman gelmeyebilir. Çentiksiz ekranlarda boyut ve yerleşimi ayarlamak gerekebilir.

## 5. Güncelleme ve sorun giderme

Uygulama açıkken yaklaşık iki saatte bir GitHub güncelleme akışı kontrol edilir. Yeni imzalı sürüm otomatik indirilir ve uygun kapanışta kurulur; macOS gerektiğinde onay isteyebilir. Ayarlar → Güncellemeler bölümünden kontrol ve indirme ayrı ayrı kapatılabilir. Yayıncı yalnız kaynak kodunu güncellerse güncelleme gelmez; imzalı dağıtım paketi ve güncelleme akışı gerekir.

Elle güncellemek için önce menüden Kıyı’yı kapat, eski uygulamayı yedekle ve yeni Kıyı.app’i aynı Uygulamalar konumuna koy. Tercihler korunur. Ad-hoc imza değiştiğinde macOS izin kaydını yenilemeni isteyebilir; Sistem Ayarları’ndan eski Kıyı kaydını kaldırıp kurulu yeni Kıyı’yı yeniden ekle. İzin veritabanını elle düzenleme.

- **Simge görünmüyor:** menü çubuğunda yer aç, başka notch uygulamasını kapat. Kıyı ayarlar kapalıyken Dock’ta görünmez.
- **⌘Q kapatmıyor:** tasarlanan davranış; tam çıkış menü çubuğundan yapılır.
- **Gelgit/tuşlar çalışmıyor:** doğru konumdaki uygulamanın iznini ve Gelgit durumunu kontrol et; uygulamayı menüden kapatıp yeniden aç.
- **Spotify beğeni çalışmıyor:** Spotify masaüstünde bir parça aç, erişilebilirlik ve otomasyon izinlerini kontrol et. Spotify arayüz güncellemeleri uyumluluğu etkileyebilir.
- **Kilit ekranı kartı yok:** müzik çalıyor mu ve Kilit ekranı seçeneği açık mı kontrol et. macOS güncellemeleri bu entegrasyonu etkileyebilir.
- **Paket açılamıyor:** dosyayı yeniden indir ve hash değerini karşılaştır. Güvenlik uyarısını körlemesine aşma; kaynağı veya kaynak koddan derlemeyi doğrula.

Sorunu https://github.com/kyrerdm/Kiyi/issues adresine macOS sürümü, işlemci, Kıyı sürümü ve tekrar adımlarıyla bildir. Kişisel dosya, hesap veya seri numarası ekleme.

## 6. Kaldırma

Menüden Kıyı’yı kapat. Uygulamalar/Kıyı.app’i Çöp Sepeti’ne taşı. Giriş öğesi etkinse Sistem Ayarları → Genel → Giriş Öğeleri’nden kapat. Gizlilik izinlerindeki Kıyı kaydını kaldırabilirsin. Tercihleri silmek zorunda değilsin; yeniden kurulum için kalabilir.

Güncellemeler bölümünde kontrol aralığı **1–168 saat** arasında değiştirilebilir (varsayılan 2 saat). Otomatik kontrol ve indirme ayrı seçeneklerdir. Son kontrol zamanı ve elle kontrol düğmesi aynı bölümde yer alır; değişiklikler yeniden açılışta korunur.

## Tam ekran oyunlar

Ayarlar → Davranış → Tam ekranda seçeneği varsayılan olarak **Daima gizle** değerindedir. Kıyı, tam ekran uygulamanın bulunduğu ekranda adayı ve tüm ada bildirimlerini gizler; görünmez panel oyun tıklamalarını yakalamaz. Tam ekrandan çıkınca geri gelir. macOS tam ekran Spaces yanında, ekranı kaplayan çerçevesiz oyun pencereleri de algılanır. Normal, menü çubuğunun altında büyütülmüş pencereler tam ekran sayılmaz. Daha önce açıkça seçilmiş “Medya uygulamasında gizle” veya “Görünür kalsın” tercihleri korunur; oyunlarda gizlemek için “Daima gizle”yi seç. Kilit ekranı oynatıcısı ayrı çalışır.

Bu algılama ek bir Ekran Kaydı veya Erişilebilirlik izni istemez. Çerçevesiz mod değişimleri yaklaşık yarım saniyede kontrol edilir. Farklı oyun motorları ve çoklu ekran donanımları ayrıca gerçek cihazda doğrulanmalıdır.

## Ada çevresindeki tıklamalar

Ada kapalıyken yalnız görünen ada etkileşim alır. Gölge ve yuvarlatılmış köşelerin dışı alttaki uygulamaya bırakılır. Açık panel ve bildirimlerde etkileşim alanı görünen boyutu takip eder. Ayara göre fareyle adanın üzerine gelerek veya adaya tıklayarak açabilirsin. Yukarı kaydırarak kapatmak için hareketi panelin üst başlığında başlat. Şarkıyı ileri veya geri almak için yatay kaydırmayı müzik zaman çizgisinde başlat.

## Spotify ve Now Playing

Müzik kaynağı “Now Playing” seçiliyken de Spotify beğeni ve karıştırma işlemleri Spotify’a yönlendirilir. Beğeni için aygıt denetimi/erişilebilirlik izni, karıştırma için macOS sorarsa Spotify otomasyon izni gerekir. Kalp ve karıştırma durumu doğrulanmış sonuçtan güncellenir; normal oynatma bilgisi yenilenince sıfırlanmaz. Spotify kapalıysa bu kontroller uygulamayı kendiliğinden açmaz.

## Tasarım ve bildirim görünümü

Ayarlar → Tasarım bölümünde **Klasik** veya **Akış** seçilir; yeniden başlatma gerekmez. Akış büyük kapaklı yatay oynatıcı, kapak yanında zaman çizgisi/kontroller ve iki satırlı yatay ses-parlaklık göstergesi sunar. Her tasarımın boyut/kapak konumu ayrı saklanır. Renk ve alt yüzey şeffaflığı ortaktır. Dar alanda takvim veya kamera da açıksa oynatıcı taşmadan daha kompakt yerleşir. macOS Hareketi Azalt seçeneği açılış geçişlerinde dikkate alınır.

Bildirim tasarımı **Kapaklı kart** veya **Minimal şerit** olabilir. Süre ve şeffaflık iki görünümde de geçerlidir. Minimal şeritte küçük kapak üstte, tek satır şarkı/sanatçı altta gösterilir. Bildirimin üzerine gelerek ana oynatıcı açılabilir; aşağı kaydırarak açılma geri eklenmemiştir.

İlk AirPods cihaz listesi ve ilk oynatma bilgisi sessizce alınır. Açılışta 2,5 saniyelik yerleşme süresinde pasif bildirimler gösterilmez; ses/parlaklık tuşları bekletilmez. Aynı anda tek geçici içerik gösterilir; tuş göstergesi AirPods/pil/müzik bildiriminden önceliklidir. Panel açıkken geçici bildirimler bastırılır ve kapanınca eski açılış bildirimleri tekrar oynatılmaz.

## Kilit ekranı tasarımı ve geri sayım

Ayarlar → Kilit ekranı bölümünden **Klasik** veya **Cam** oynatıcı seçilir. Cam, solda büyük kapaklı tek yatay ve şeffaf karttır. Kart genişliği 300–480, küçük kapak 64–112 puan arasında ayarlanır. Kapağa tıklanınca kapak kartın üstünde büyür ve albüm atmosferi açılır; küçük kopyası kaldırılır. Büyük kapağa yeniden tıklanınca yatay karta dönülür. Kart, Touch ID alanından uzak tutularak ekranın orta bölgesine yerleşir. Klasik düzen büyük kapak görünümünü korur. Yazı ve düğmeler kapakla birlikte küçülmez.

Kıyı kilit ekranına yalnız medya oynatıcısı ekler; özel saat, tarih veya ek durum paneli çizmez. macOS’un özgün saati ve kimlik doğrulama alanı korunur. Daha önce özel saat için sistem saatini kapattıysan Sistem Ayarları’ndaki **Büyük saati göster** seçeneğini yeniden etkinleştir. Kıyı bu sistem tercihini değiştirmez.

Ayarlar → **Canlı etkinlikler** bölümündeki geri sayım 1–180 dakika arasında başlatılabilir. Adadaki turuncu göstergeye tıklamak duraklatır/sürdürür; sağ tıklama veya ayarlardan bitirilebilir. Ses/parlaklık ve bağlantı bildirimleri önceliklidir. Sayaç yeniden açılışta kalan gerçek süreyi korur; uygulama kapalıyken sesli alarm vermez.

CI, macOS 26 çalıştırıcısında Xcode 26+ ve macOS 26+ SDK kullanır. Bu araç gereksinimi uygulamanın macOS 14 dağıtım hedefini değiştirmez. Hata halinde derleyici hataları konsolda, tam log Kiyi-build-diagnostics artifact’inde bulunur. CI yüklemesi yalnız hazırlanmış DMG, ZIP ve SHA-256 dosyasını tarar; kurulum klasörünün Applications kısayolunu izlemez.

## Matris tam ekran koruyucu

Matris bir oynatıcı teması değil, ekranın tamamını dolduran gerçek bir macOS `.saver` bileşenidir. Kıyı → Ayarlar → **Ekran koruyucu** bölümünde **Matris'i yükle / güncelle** düğmesine bas; macOS'in kurulum penceresini tamamla. Ardından macOS ekran koruyucu ayarlarında **Kıyı Matris** seç. DMG içindeki **Kıyı Matris.saver** dosyası da aynı kurulumu açar. Güncellemeden sonra bu düğmeyle kurulu ekran koruyucuyu da güncelle; Kıyı'nın otomatik güncellenmesi ayrı kurulan `.saver` kopyasını değiştirmez.

Canlı şarkı bilgisi için Kıyı açık kalır. Font, boyut, metin/vurgu rengi, LED parlaması, kapak rengi ve sözler aynı ayarlar bölümünden değişir. Sözler bulunabiliyorsa gösterilir; eşzamanlı olmayan sözlere sahte zamanlama uygulanmaz. Oynatma çubukları görsel animasyondur, gerçek ses spektrumu değildir. Bilgiler, macOS’in yerel süreçler arası bildirimleriyle koruyucuya iletilir ve koruyucunun kendi tercihlerinde saklanır; internet üzerinden gönderilmez. Yerel bildirimler aynı kullanıcı oturumundaki diğer uygulamalarca da gözlenebilir; Kıyı kapanınca eski parça canlıymış gibi gösterilmez. **Matris'e müzik bilgisi gönder** kapatılarak paylaşım durdurulabilir.

Fare/klavye hareketi ekran koruyucudan çıkar; kilit açma ve sistem saati macOS'e aittir. Ekran koruyucu başlama zamanı, kilitleme/parola ve ekranın kapanma süresi macOS ayarlarından belirlenir. Kıyı kilit güvenliğini değiştirmez. **Tam ekran önizle**, gerçek kilit oturumunun yerine geçmez; tıklama veya Esc ile kapanır. Universal derleme ve önizleme testi, tüm macOS ekran koruyucu hostları üzerinde gerçek kilit oturumu testi yapıldığı anlamına gelmez.

Kaldırmak için macOS'in ekran koruyucu yönetimini kullan veya yalnız kurduğun `Kıyı Matris.saver` dosyasını kullanıcı `Library/Screen Savers` klasöründen kaldır.

## Klavye temizleme

Menü çubuğu → Kıyı → **Klavye temizle**. Normal tuşlar, değiştirici tuşlar ve macOS'in uygulamaya ilettiği medya tuşları **60 saniye** engellenir; fare ve trackpad çalışır. Menüde **Temizlemeyi bitir** ile erken açabilirsin. Süre bitince, uykuya geçince veya ekran kilitlenince mod kapanır. Erişilebilirlik izni gerekir; izin veya olay dinleyicisi başarısızsa klavye engellenmez. Tuşlar kaydedilmez.

Güç düğmesi, Touch ID, güvenli giriş alanları ve macOS'in koruduğu sistem kısayolları uygulama tarafından bütünüyle engellenemez. Temizlerken bunlara basma; bu özellik fiziksel klavyenin elektriğini kesmez.

## Adada Takvim

Adanın sol üstündeki ev ve dosya rafı simgelerinin yanında **takvim** simgesi vardır. Tıklayınca ay görünümü ve seçili günün etkinlikleri için ada genişler. Bugün, önceki/sonraki ay ve takvim filtresi kullanılabilir. Apple Takvim hesapları EventKit üzerinden okunur; **Takvim erişimi ver** ile macOS'in tam takvim erişimi istenir. Kullanıcı bu izni kendisi verir.

**Etkinlik ekle** ve etkinlik satırları, klavyeyle rahat düzenleme için ayrı bir ayrıntı penceresi açar. Başlık, takvim, başlangıç/bitiş, tüm gün, konum ve notlar düzenlenir. Kaydet, değişikliği Apple Takvim'e de işler. Silme önce onay ister. Tekrarlayan etkinliklerde değişiklik/silme yalnız seçili tekrar içindir. Salt okunur/abonelik takvimleri görüntülenir; değiştirilemez. Yeni takvim hesabı ekleme ve tekrar kuralını yönetme Apple Takvim uygulamasından yapılır.

## Uygulama Kilidi ve Gizlilik

Ayarlar → **Uygulama Kilidi ve Gizlilik** bölümünde Kıyı için 4, 6 veya 8 haneli bir PIN oluştur. Mevcut Kıyı parolanı kullanmaya devam edebilir veya parola değiştirme ekranından PIN’e geçebilirsin. **Uygulama ekle** ile koruyacağın uygulamaları seç, sonra **Korumayı etkinleştir** seçeneğini aç. Menü çubuğundaki Kıyı simgesi → **Uygulama Kilidi** bölümünden korumayı yönetebilir ve tüm seçili uygulamaları yeniden kilitleyebilirsin.

Kilitli bir uygulama öne geldiğinde Kıyı onu gizlemeyi dener ve uygulamanın görünür pencere alanına bulanıklık koyar ve parolayı Kıyı adasında ister. Doğru parola girildiğinde bulanıklık yumuşakça kaybolur. macOS’in Hareketi Azalt ve Saydamlığı Azalt ayarları uygulanır. **Yeniden kilitle** ayarında hemen, 2 dakika sonra, 3 dakika sonra veya uygulamadan çıkınca seçenekleri vardır. Süre, başka bir uygulamaya geçtiğinde veya pencereyi gizlediğinde başlar. Süre dolmadan dönersen sayaç iptal olur. Uygulamadan çıkmak, Mac’i uyutmak veya ekranı kilitlemek korumayı hemen devreye alır. Açık korumayı kapatmak ve kilit listesini değiştirmek de parola ister. **Parolayı yenile**, macOS’in kendi kimlik doğrulamasını kullanır.

Kıyı, parolanın tuzlu doğrulama kaydını kullanıcının özel Application Support dizininde tutar. Eski kayıt macOS tarafından sessizce okunabiliyorsa doğru parola girildiğinde taşınır. Aksi durumda Ayarlar → Uygulama Kilidi ve Gizlilik → Parolayı yenile ile bir defalığına macOS kimlik doğrulaması kullanılır. Parola girişi Kıyı’nın kendi alanıyla sınırlıdır. Finder ve Sistem Ayarları gibi yönetim uygulamaları kilit listesine alınmaz. macOS bazı tam ekran veya özel pencereleri gizlemeyi reddedebilir. Bu özellik, Kıyı çalışırken uygulama pencereleri için bir gizlilik katmanıdır. Verilerin şifrelenmesi, bildirim önizlemeleri ve macOS oturum güvenliği ayrı ayarlardır. [Fortify’nin yaklaşımı](https://github.com/aadityesh/fortify/blob/main/docs/ARCHITECTURE.md) referans alındı.
