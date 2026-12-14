function p = parametreler()
%PARAMETRELER Tesis, batarya, ekonomi ve frekans modeli için temel değerler.
%   Tüm güçler MW, enerjiler MWh, para birimi reel (2025) ABD doları.
%   Kaynaklı değerlerin dayanağı raporun "Varsayımlar" tablosunda verilmiştir.

%% Saha
p.saha.ad   = 'Konya-Karapınar';
p.saha.lat  = 37.72;
p.saha.lon  = 33.55;
p.saha.egim = 30;      % derece, güneye bakan sabit montaj
p.saha.utc  = 3;       % TSİ = UTC+3 (yaz saati uygulaması yok)

%% GES
p.pv.P_dc       = 65;      % DC kurulu güç [MWp]
p.pv.P_inv      = 60;      % toplam evirici AC gücü [MW]
p.pv.P_bag      = 50;      % 154 kV bağlantı noktası sınırı [MW]
p.pv.gamma      = -0.0035; % güç sıcaklık katsayısı [1/°C] (c-Si)
p.pv.U0         = 26.9;    % Faiman ısıl kaybı [W/m2K] (PVGIS c-Si, serbest montaj)
p.pv.U1         = 6.2;     % Faiman rüzgâr katsayısı [W s/m3K]
p.pv.k_opt      = 0.94;    % yansıma, spektrum, düşük ışınım (PVGIS ile kalibre)
p.pv.k_dc       = 0.905;   % DC kayıp çarpanı (kirlenme, uyumsuzluk, kablo, LID)
p.pv.k_ac       = 0.980;   % AC kayıp çarpanı (OG kablo, 33/154 kV trafo)
p.pv.inv_k      = [0.005 0.005 0.010]; % evirici kaybı k0+k1*x+k2*x^2 (x = P/P_inv)
p.pv.yaslanma   = 0.005;   % yıllık üretim düşümü [1/yıl]

%% Batarya (LFP, AC bağlı, yalnız GES üretimiyle şarj)
p.bess.eta_rt   = 0.88;    % AC-AC gidiş dönüş verimi
p.bess.eta_c    = sqrt(p.bess.eta_rt);
p.bess.eta_d    = sqrt(p.bess.eta_rt);
p.bess.soc_min  = 0.05;
p.bess.soc_max  = 0.95;
p.bess.sigma    = 1e-4;    % saatlik öz deşarj
p.bess.a_tak    = 0.010;   % takvim yaşlanması [SOH/yıl]
p.bess.N_omur   = 6000;    % %100 DoD eşdeğer çevrim ömrü (SOH 1.0 -> 0.8)
p.bess.SOH_son  = 0.70;    % bu değerin altında modül yenilenir
p.bess.E_alt    = 0;       % PFK için alt yönde ayrılan enerji [MWh]
p.bess.E_ust    = 0;       % PFK için üst yönde ayrılan enerji [MWh]

%% Ekonomi
p.eko.omur       = 25;     % proje ömrü [yıl]
p.eko.r          = 0.08;   % reel iskonto oranı
p.eko.c_pv       = 691;    % GES yatırım maliyeti [$/kWp]
p.eko.om_pv      = 12;     % GES işletme bakım [$/kWp-yıl]
p.eko.c_bess_E   = 130;    % batarya enerji bileşeni [$/kWh]
p.eko.c_bess_P   = 80;     % PCS + denge bileşeni [$/kW]
p.eko.om_bess    = 0.015;  % yıllık İB, batarya yatırımının oranı
p.eko.yenileme   = 0.50;   % modül yenileme maliyeti / ilk enerji bileşeni
p.eko.dengesizlik= 2.0;    % GES tahmin/dengesizlik maliyeti [$/MWh]
% Ders notlarındaki sermaye yüzdesi p = pf + pa + pt + pi
p.eko.pf = 0.08;           % faiz
p.eko.pa = 1/25;           % amortisman
p.eko.pt = 0.01;           % tamir
p.eko.pi = 0.01;           % idari

% LP'de bir MWh deşarjın yaşlanma maliyeti [$/MWh]
p.bess.c_deg = p.eko.yenileme * p.eko.c_bess_E * 1e3 / ...
               (p.bess.N_omur * (p.bess.soc_max - p.bess.soc_min));

%% Batarya boyutu taraması
p.tarama.P = [5 10 20 30 40 50];   % MW
p.tarama.h = [1 2 3 4];            % saat (kapasite = P*h)

%% Ayrıntılı incelenen temel batarya
% TEİAŞ teknik kriterleri (30.12.2024) Md. 7 ve 8: PFK ve SFK için iletime bağlı,
% en az 30 MW kurulu güç.
p.temel.P = 30;    % MW
p.temel.h = 2;     % saat

%% İletim tarifesi: EPDK Kurul Kararı 14204 (30.12.2025), Konya = 8. tarife bölgesi
% Üretim ve tüketim tarafı için sabit (TL/MW-yıl) ile değişken ve sistem işletim
% (TL/MWh) bedelleri. Yöntem Bildirimi Md. 4.1: müstakil depolama dördünü de öder,
% üretim tesisi üretim tarafını öder.
p.tarife.kur      = 45.98;                 % TL/$, 2026 Ocak-Ekim ortalaması (PTF TL/$ oranı)
p.tarife.g_sabit  = 183166.40 / p.tarife.kur;        % üretim sabit [$/MW-yıl]
p.tarife.t_sabit  = 233106.90 / p.tarife.kur;        % tüketim sabit [$/MW-yıl]
p.tarife.g_enerji = (109.68 + 60.71) / p.tarife.kur; % üretim değişken + işletim [$/MWh]
p.tarife.t_enerji = (84.36 + 45.34) / p.tarife.kur;  % tüketim değişken + işletim [$/MWh]

%% Primer frekans kontrolü (PFK) kapasite geliri (GES'e bütünleşik batarya)
p.pfk.emre_amade = 0.95;  % yıllık kullanılabilirlik
p.pfk.tau        = 0.625; % yön başına enerji payı [saat] (1,25 MWh/MW'ın yarısı)
p.pfk.ER_min     = 1.25;  % asgari enerji/rezerv oranı [MWh/MW]
p.pfk.kullanim   = 0.10;  % ortalama |dP|/P_pfk (0,081 C x 1,25 saat, Jacqué vd. 2022)
p.pfk.oranlar    = [0 0.2 0.4 0.6 0.8 1.0];  % batarya gücünün PFK'ya ayrılan payı

%% Müstakil batarya (ayrı ölçüm ve bağlantı, tedarik lisansı, şebekeden şarj serbest)
p.mus.c_bag  = 150;   % ayrı 154 kV bağlantı [$/kW]; tek ihale bedeline dayalı büyüklük
p.mus.k_tarife = 1;   % iletim bedeli çarpanı (duyarlılık için)
p.mus.bedel_c = p.tarife.t_enerji;  % şebekeden çekilen enerji için [$/MWh]
p.mus.bedel_d = p.tarife.g_enerji;  % şebekeye verilen enerji için [$/MWh]
p.mus.sabit   = p.tarife.g_sabit + p.tarife.t_sabit;  % sabit bedel toplamı [$/MW-yıl]
p.mus.A      = 0.95;  % yan hizmet emre amadelik oranı (saha verisi > %96,5)
p.mus.ER_p   = 1.25;  % PFK asgari enerji/rezerv oranı (TEİAŞ Md. 7/1-i)
p.mus.ER_s   = 2.25;  % SFK asgari enerji/rezerv oranı (TEİAŞ Md. 8/1-g)
p.mus.tau_p  = p.mus.ER_p/2;  % PFK için yön başına enerji payı [saat]
p.mus.tau_s  = p.mus.ER_s/2;  % SFK için yön başına enerji payı [saat]
p.mus.u_p    = 0.10;  % PFK ortalama |dP|/rezerv (0,081 C x 1,25 saat, Jacqué vd. 2022)
p.mus.u_s    = 0.15;  % SFK ortalama |dP|/rezerv; varsayım, duyarlılığa alındı
p.mus.m      = [0.1 0.25 0.5 1];   % yan hizmet fiyat çarpanı ızgarası
p.mus.h      = [1.25 1.5 2 3 4];   % süre taraması [saat]
end
