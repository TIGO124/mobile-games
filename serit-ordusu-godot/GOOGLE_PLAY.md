# Gerçek parayla satış (Google Play)

Mağazadaki yeşil fiyat düğmeleri Google Play üzerinden ödeme alır. Kod hazır (`scripts/billing.gd`), ama gerçek ödeme için aşağıdakiler gerekir. Bunlar olmadan düğme "Google Play'den yüklenince açılacak" yazar ve hiçbir şey satmaz.

## Ürünler

Play Console'da "Uygulama içi ürünler" altında, tek seferlik (tüketilmeyen) ürün olarak:

| Ürün kimliği | Mağazadaki adı | Fiyat |
|---|---|---|
| `noads` | Reklamsız | 54,99 TL |
| `unit_super` | Süper asker | 149,99 TL |
| `unit_heli` | Helikopter | 249,99 TL |
| `unit_tank` | Tank | 399,49 TL |

## Senin yapacakların

1. Google Play Console geliştirici hesabı aç (bir kerelik kayıt ücreti var).
2. Ödeme profilini (payments profile) kur. Satış geliri buraya gelir.
3. Uygulamayı Play Console'a yükle (en az bir test kanalına, örneğin dahili test).
4. Yukarıdaki dört ürünü aynı kimliklerle tanımla ve etkinleştir.
5. Test için kendi hesabını "lisans testçisi" olarak ekle, böylece gerçek para çekilmeden denenir.

## Benim yapacaklarım (hesap açılınca)

- Godot'nun resmi GodotGooglePlayBilling eklentisini `addons/GodotGooglePlayBilling/` altına koyup Android derlemesini Gradle ile yapmak.
- Play sürümünde oyunun kendi kendini güncelleme düğmesini kapatmak, çünkü Google Play uygulamaların kendilerini Play dışından güncellemesine izin vermiyor.
- Play'e yüklenecek AAB dosyasını üretmek.

## Altın

Birimler altınla satılmaz, yalnızca Google Play'den TL ile. Daha önce altınla alınmış birimler oyuncuda kalır. Altın, bölüm sonu ödülü olarak gelmeye ve menüdeki Asker, Güç ve Gelir yükseltmelerinde harcanmaya devam eder.
