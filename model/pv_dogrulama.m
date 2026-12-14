%PV_DOGRULAMA GES modelini PVGIS'in kendi hesabıyla on hava yılı üzerinden karşılaştırır.
kok = fileparts(mfilename('fullpath'));
p   = parametreler();
T   = pvgis_oku(fullfile(kok, '..', 'veri', 'pvgis_karapinar_2014_2023.csv'), p.saha.utc);
hv  = hava_yillari(T);
yillar = [hv.yil];
H = [hv.H];
[~, i] = min(abs(H - mean(H)));
fprintf('Yıllık ışınım [kWh/m2]: '); fprintf('%d:%.0f ', [yillar; H]); fprintf('\n');
fprintf('Ortalama %.0f, std %.1f (%%%.1f), ortalamaya en yakın yıl %d (%.0f)\n', ...
    mean(H), std(H), 100*std(H)/mean(H), yillar(i), H(i));

% PVGIS çıktısı 1 kWp ve %14 sistem kaybı içindir. Karşılaştırmada model de
% 1 MWp alınır ve evirici sınırı kaldırılır (MWh/MWp = kWh/kWp).
pv = p.pv; pv.P_dc = 1; pv.P_inv = 1.5;
fprintf('\n%-6s %10s %10s %8s\n', 'Yıl', 'Model', 'PVGIS', 'Fark %');
Yv = zeros(numel(yillar), 3);
Am = zeros(numel(yillar), 12); Ap = Am;
Pm = zeros(8760*numel(yillar), 1); Pg = Pm;
for k = 1:numel(yillar)
    s = pv_model(hv(k).G, hv(k).Ta, hv(k).WS, pv);
    Em = sum(s.P_ac); Ep = sum(hv(k).P_pvgis)/1000;
    Yv(k,:) = [Em Ep 100*(Em-Ep)/Ep];
    fprintf('%-6d %10.0f %10.0f %8.2f\n', yillar(k), Em, Ep, Yv(k,3));
    ay = month(hv(k).zaman);
    for m = 1:12
        Am(k,m) = sum(s.P_ac(ay == m)); Ap(k,m) = sum(hv(k).P_pvgis(ay == m))/1000;
    end
    j = (k-1)*8760 + (1:8760);
    Pm(j) = s.P_ac; Pg(j) = hv(k).P_pvgis;
end
fprintf('Ortalama fark %%%.2f\n', mean(Yv(:,3)));
r = corrcoef(Pm, Pg);
fprintf('On yıl saatlik r = %.4f, RMSE = %.1f W/kWp\n', r(1,2), sqrt(mean((1000*Pm - Pg).^2)));
for m = 1:12
    fprintf('Ay %2d: model %6.1f  PVGIS %6.1f kWh/kWp\n', m, mean(Am(:,m)), mean(Ap(:,m)));
end

% Zaman hizası: ortalama günlük profil
sa = mod(0:8759, 24)';
prof = zeros(24,1);
Gt = mean([hv.G], 2);
for h = 0:23, prof(h+1) = mean(Gt(sa == h)); end
fprintf('Saatlik ort. G (TSİ 0-23): '); fprintf('%.0f ', prof); fprintf('\n');

% DC/AC oranına göre kırpma (50 MW sınır, evirici P_dc/1.083), on yıl ortalaması
fprintf('\nDC/AC  P_dc   E_ac[GWh]  E_sinir[GWh]  kirpilan%%  maksP_ac  KF%%\n');
for oran = [1.2 1.3 1.4 1.5 1.6]
    pv2 = p.pv; pv2.P_dc = oran*p.pv.P_bag; pv2.P_inv = pv2.P_dc/1.083;
    Eac = 0; Eg = 0; Pm2 = 0;
    for k = 1:numel(yillar)
        s2 = pv_model(hv(k).G, hv(k).Ta, hv(k).WS, pv2);
        Eac = Eac + sum(s2.P_ac)/numel(yillar);
        Eg = Eg + sum(min(s2.P_ac, p.pv.P_bag))/numel(yillar);
        Pm2 = max(Pm2, max(s2.P_ac));
    end
    fprintf('%.1f   %5.1f  %8.1f  %10.1f  %8.2f  %8.1f  %5.1f\n', oran, pv2.P_dc, Eac/1e3, Eg/1e3, ...
        100*(Eac-Eg)/Eac, Pm2, 100*Eg/(p.pv.P_bag*8760));
end
