function hv = hava_yillari(T)
%HAVA_YILLARI PVGIS tablosunu 8760 saatlik on takvim yılına böler (2014-2023).
%   Her hava yılı ayrı ayrı simüle edilir ve sonuçların ortalaması alınır.
%   Saatleri veya mevsimleri ortalamak bulutlu günleri yok eder, öğle tepesini
%   düşürür ve kırpmayı olduğundan az gösterir; bu yüzden girdi ortalanmaz.
%   29 Şubat çıkarılır. TSİ'ye geçişte 2014'ün ilk 3 saati (gece) veride yoktur;
%   bu saatlerde ışınım sıfır, sıcaklık ve rüzgâr ilk kayıtlı değer alınır.
yillar = 2014:2023;
hv = struct('yil', {}, 'G', {}, 'Ta', {}, 'WS', {}, 'P_pvgis', {}, 'zaman', {}, 'H', {});
for k = 1:numel(yillar)
    Y = T(year(T.zaman) == yillar(k), :);
    Y(month(Y.zaman) == 2 & day(Y.zaman) == 29, :) = [];
    eksik = 8760 - height(Y);
    assert(eksik >= 0 && eksik <= 3, 'Hava yili %d beklenmedik uzunlukta', yillar(k));
    if eksik > 0
        E = Y(1:eksik, :);
        E.zaman = Y.zaman(1) - hours(eksik:-1:1)';
        E.G(:) = 0; E.P_pvgis(:) = 0; E.Ta(:) = Y.Ta(1); E.WS(:) = Y.WS(1);
        Y = [E; Y]; %#ok<AGROW>
    end
    hv(k).yil = yillar(k);
    hv(k).G = Y.G; hv(k).Ta = Y.Ta; hv(k).WS = Y.WS; hv(k).P_pvgis = Y.P_pvgis;
    hv(k).zaman = Y.zaman;
    hv(k).H = sum(Y.G)/1000;
end
end
