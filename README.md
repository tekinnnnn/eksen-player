# Eksen Player

Mac menü çubuğunda Radyo Eksen: canlı yayın, çalan şarkı, son 5 şarkı ve Spotify'da beğenme.

Resmi bir Radyo Eksen uygulaması değildir.

## Kurulum

macOS 14+ ve Xcode gerekir.

```bash
./build.sh
open build/Eksen.app
```

## Spotify

1. [Spotify Dashboard](https://developer.spotify.com/dashboard)'da Web API kullanan bir uygulama oluştur. Hesabın Premium olmalı.
2. Redirect URI olarak `eksen-player://callback` ekle.
3. Client ID'yi uygulamada sorulduğunda gir ya da derlemeden önce `.client-id` dosyasına yazıp uygulamaya göm.

Gömülü ID'yi uygulama sahibi ve User Management'ta eklediği en fazla 5 kişi kullanabilir.
