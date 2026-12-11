# Şerit Ordusu (eski web sürümü)

> Oyun artık Godot 4 ile yapılıyor: [serit-ordusu-godot](../serit-ordusu-godot). Bu klasör saklanıyor ama APK'sı artık derlenmiyor.

Dikey oynanan 3D kalabalık koşucu-nişancı. Mavi askerleri sağa sola sürükleyip kapıları, sandıkları ve düşman tankını vuruyorsun.

## Telefona kurmak (Android)

1. Telefonda [Releases](https://github.com/TIGO124/mobile-games/releases) sayfasını aç ve en üstteki sürümde `serit-ordusu-1.0.X.apk` dosyasına dokun.
2. İndirme bitince dosyayı aç. Telefon "bilinmeyen kaynaklardan yükleme" izni isterse, tarayıcına (Chrome gibi) bu izni ver ve geri dön.
3. **Yükle**'ye dokun. Play Protect uyarı gösterirse **Yine de yükle**'yi seç.

## Güncelleme

`main` dalına oyunla ilgili her değişiklik gönderildiğinde GitHub Actions oyunu test eder, APK'yı derler ve yeni bir sürüm (release) yayınlar.
Oyunun ana menüsündeki **Güncelle** düğmesi bu sürümlere bakar. Yeni sürüm varsa indirip Android'in kurulum ekranını açar. İlk seferde Android, Şerit Ordusu'na uygulama yükleme izni vermeni ister.

## Klasörler

- `www/` oyunun kendisi: `index.html`, Three.js (r128) ve yazı tipleri. İnternetsiz çalışır; tarayıcıda doğrudan açılabilir.
- `android/` oyunu tam ekran gösteren küçük Android uygulaması (WebView) ve güncelleme köprüsü.
- `tests/smoke.mjs` oyunu telefon boyutunda başsız Chrome'da açıp hata arayan test.

## İmza anahtarı

Bir güncellemenin eski uygulamanın üstüne kurulabilmesi için her APK aynı anahtarla imzalanmalı. Kolaylık için anahtar `android/keystore/` içinde, depoyla birlikte duruyor.
Depo herkese açık olduğu için bu anahtar gizli değil. Daha güvenli olsun istersen yeni bir anahtarı GitHub Secrets'a koyup `SERIT_KEYSTORE`, `SERIT_KEYSTORE_PASSWORD`, `SERIT_KEY_ALIAS`, `SERIT_KEY_PASSWORD` ortam değişkenleriyle verebilirsin; o zaman telefondaki uygulamayı bir kez silip yeniden kurman gerekir.
