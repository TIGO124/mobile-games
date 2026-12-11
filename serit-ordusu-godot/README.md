# Şerit Ordusu (Godot 4)

Oyunun telefonda akıcı çalışması için Godot 4 ile yeniden yapılmış sürümü. Kurallar, bölümler, silahlar, kapılar, sandıklar ve tank eski web sürümüyle aynı.
Eski web sürümü `../serit-ordusu/` klasöründe duruyor ama artık APK'sı derlenmiyor.

## Neler farklı

- Her asker kendi önüne dümdüz ateş eder ve mermiler gerçek mermi olarak uçar. Sadece tank savaşında atışlar tanka gider.
- Askerler, düşmanlar, silahlar, tank ve gemi Quaternius'un ücretsiz (CC0) modelleri; `tools/bake_models.py` bunları telefona uygun hale getirir. Helikopter ve minigun kodla çiziliyor. Ayrıntı: `CREDITS.md`.
- Bütün askerler, düşmanlar ve mermiler birkaç çizim çağrısıyla çizilir (MultiMesh). Telefon yavaşlarsa oyun 3D çözünürlüğü kendisi düşürür.
- Kayıt (`user://save.cfg`) yeni: eski uygulamadaki altın ve bölüm buraya taşınmaz.

## Telefona kurmak

[Releases](https://github.com/TIGO124/mobile-games/releases) sayfasındaki en yeni `serit-ordusu-1.0.X.apk` dosyasını indirip aç. Eski uygulama kuruluysa menüdeki **Güncelle** düğmesi bu sürümü kendisi bulur ve eskisinin üstüne kurar (aynı paket adı ve aynı imza anahtarı).

## Bilgisayarda açmak

Godot 4.5'i indirip bu klasördeki `project.godot` dosyasını aç, sonra ▶ ile çalıştır. Fareyle sağa sola sürükleyebilir ya da ok tuşlarını kullanabilirsin.

## Klasörler

- `scripts/game.gd` oyunun kendisi: dünya, askerler, mermiler, engeller, tank, kamera.
- `scripts/levels.gd` bölüm düzenleri (eski sürümle aynı tohumlardan).
- `scripts/ui.gd` menü, üst çubuk, paneller. `scripts/updater.gd` Güncelle düğmesi. `scripts/synth.gd` sesler.
- `tests/driver.gd` CI'da oyunu otomatik pilotla oynatan test: `godot --headless --path . -- --test`.
- `export_presets.cfg` Android dışa aktarımı; sürüm numarasını ve imzayı CI doldurur.
