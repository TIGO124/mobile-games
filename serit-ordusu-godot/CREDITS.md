# Emeği geçenler

## 3D modeller: Quaternius (CC0 1.0)

Bütün 3D modeller [Quaternius](https://quaternius.com)'un ücretsiz paketlerinden geliyor. Paketlerin lisansı
[CC0 1.0 Universal](https://creativecommons.org/publicdomain/zero/1.0/) (kamu malı): ticari kullanım dahil serbest, isim vermek zorunlu değil ama biz yine de veriyoruz.

| Paket | Oyunda neyi kullanıyoruz | Kaynak dosyalar |
| --- | --- | --- |
| [Toon Shooter Game Kit](https://quaternius.com/packs/toonshootergamekit.html) | Mavi askerler (Character_Soldier), kırmızı düşmanlar ve süper asker (Character_Enemy, Character_Soldier), silahlar (Pistol, SMG, Shotgun, AK, Sniper, RocketLauncher, Sniper_2), tank (Environment/Tank) | `assets/models/quaternius/toon-shooter-game-kit/` |
| Ships | Gemi boss'u (Sail ship) | `assets/models/quaternius/ships/` |
| Tanks (LowPoly Models) | Şimdilik kullanılmıyor | `assets/models/quaternius/tank-pack/` |

Kaynak dosyalar APK'ya girmez. `tools/bake_models.py` onları duruşa sokar, renklerini takıma göre değiştirir,
üçgen sayısını azaltır (asker başına yaklaşık 700) ve `assets/baked/*.bin` dosyalarına yazar; oyun yalnızca bunları yükler.
Helikopter pakette olmadığı için kodla çiziliyor, minigun da öyle.

## Simgeler

Menü, mağaza, ayarlar, para, birim ve silah simgeleri ile uygulama simgesi oyunun sahibi tarafından ChatGPT ile üretildi
(`assets/icons/chatgpt/`). `tools/make_icons.py` bunları küçültüp `assets/icons/game/` altına ve `icon*.png` dosyalarına yazar.
