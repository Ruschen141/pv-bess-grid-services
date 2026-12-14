function v = veri_hazirla(p)
%VERI_HAZIRLA On hava yılı ile iki fiyat dönemini aynı 8760 saate oturtur.
%   Hava verisi takvim günü (ay-gün-saat) üzerinden fiyat dönemine eşlenir.
%   v.hava tüm yılları içerir ve hesaplar bunun üzerinden yapılır. v.G, v.Ta, v.WS
%   ve v.P_pvgis ışınımı ortalamaya en yakın yılı tutar; yalnız örnek gün şekilleri
%   ve saatlik doğrulama içindir.
kok = fileparts(mfilename('fullpath'));
T = pvgis_oku(fullfile(kok, '..', 'veri', 'pvgis_karapinar_2014_2023.csv'), p.saha.utc);
F = ptf_oku(fullfile(kok, '..', 'veri', 'epias_ptf_2024_2026.csv'));
opt = detectImportOptions(fullfile(kok, '..', 'veri', 'epias_yan_hizmet_saatlik.csv'), 'Delimiter', ',');
opt = setvartype(opt, 'zaman_tsi', 'char');
Yh = readtable(fullfile(kok, '..', 'veri', 'epias_yan_hizmet_saatlik.csv'), opt);
Yh.zaman = datetime(Yh.zaman_tsi, 'InputFormat', 'yyyy-MM-dd HH:mm');

v.hava = hava_yillari(T);
v.yillar = [v.hava.yil];
v.H = [v.hava.H];
[~, i] = min(abs(v.H - mean(v.H)));
v.temsili_yil = v.yillar(i);
v.G = v.hava(i).G; v.Ta = v.hava(i).Ta; v.WS = v.hava(i).WS; v.P_pvgis = v.hava(i).P_pvgis;

% Fiyat dönemleri
d = {'2025',   datetime(2025,1,1),  datetime(2026,1,1);
     'Son12',  datetime(2025,11,1), datetime(2026,11,1)};
for k = 1:size(d,1)
    D = F(F.zaman >= d{k,2} & F.zaman < d{k,3}, :);
    assert(height(D) == 8760, 'Fiyat donemi 8760 saat olmali');
    % Yan hizmet fiyatlarını dolara çevir. Kur, PTF'nin TL ve $ sütunlarının
    % oranından alınır; çok düşük fiyatlı saatlerde oran yuvarlamadan bozulduğu
    % için bu saatler dışlanır ve 25 saatlik medyanla düzeltilir.
    [var, yer] = ismember(D.zaman, Yh.zaman);
    assert(all(var), 'Yan hizmet verisi fiyat donemini kapsamali');
    kur = D.ptf_tl ./ D.ptf_usd;
    kur(D.ptf_usd < 1) = NaN;
    kur = movmedian(fillmissing(kur, 'nearest'), 25);
    D.pfk_usd = Yh.pfk_tl_mw_saat(yer) ./ kur;
    D.sfk_usd = Yh.sfk_tl_mw_saat(yer) ./ kur;
    D.pfk_mw  = Yh.pfk_miktar_mw(yer);
    D.sfk_mw  = Yh.sfk_miktar_mw(yer);
    % Hava yılı Ocak-Aralık sırasında olduğu için fiyatı da takvime göre sırala
    [~, s] = sort(month(D.zaman)*1e4 + day(D.zaman)*1e2 + hour(D.zaman));
    D = D(s, :);
    v.fiyat.(['F' d{k,1}]) = D;
end
v.gun = (datetime(2025,1,1):hours(1):datetime(2025,12,31,23,0,0))';  % takvim ekseni
end
