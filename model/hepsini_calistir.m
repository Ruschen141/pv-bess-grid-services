%HEPSINI_CALISTIR Ödevin tüm simülasyonlarını sırayla çalıştırır (dört çekirdekte yaklaşık 30 dakika).
%
%   Girdiler (..\veri):
%     pvgis_karapinar_2014_2023.csv  PVGIS 5.3 saatlik ışınım, sıcaklık, rüzgâr
%     epias_ptf_2024_2026.csv        EPİAŞ saatlik piyasa takas fiyatı
%     epias_pfk_aylik.csv            EPİAŞ aylık PFK/SFK kapasite fiyatı ve miktarı
%     epias_yan_hizmet_saatlik.csv   EPİAŞ saatlik PFK/SFK kapasite fiyatı ve miktarı
%
%   Akış:
%     pv_dogrulama           GES modeli ile PVGIS karşılaştırması (on hava yılı)
%     ptf_inceleme           Fiyat verisinin bütünlük kontrolü ve özeti
%     lp_dogrulama           LP'nin enerji dengesi ve kısıt kontrolleri
%     calistir_A             Katman A: boyut taraması, duyarlılıklar, PFK + arbitraj
%     calistir_B             Katman B: müstakil batarya, arbitraj + PFK + SFK
%     calistir_C             Katman C: senaryolar ve analitik sağlama
%     sekiller_ciz           Rapor şekilleri (..\sonuclar\sekiller)
%     ozet_disari            Raporun kullandığı sayılar (..\sonuclar\ozet.json)
%
%   Parametrelerin tamamı parametreler.m ve frekans_parametreleri.m içindedir.
%   frekans_ges_bess.slx yalnız dosya yoksa kurulur, böylece modele elle yapılan
%   düzeltmeler korunur. Baştan kurmak için: frekans_model_olustur
cd(fileparts(mfilename('fullpath')));
% Betikler aynı çalışma alanını paylaşır, değişkenler çakışmasın diye her
% adımdan sonra temizlenir.
pv_dogrulama;  clearvars;
ptf_inceleme;  clearvars;
lp_dogrulama;  clearvars;
calistir_A;    clearvars;
calistir_B;    clearvars;
calistir_C;    clearvars;
sekiller_ciz;
ozet_disari;
