%PTF_INCELEME Fiyat verisinin bütünlük kontrolü ve özet istatistikleri.
kok = fileparts(mfilename('fullpath'));
F = ptf_oku(fullfile(kok, '..', 'veri', 'epias_ptf_2024_2026.csv'));
fprintf('Kayıt %d, %s -> %s\n', height(F), string(F.zaman(1)), string(F.zaman(end)));
dt = diff(F.zaman);
fprintf('Saat adımı dışı aralık: %d, tekrar: %d, NaN: %d\n', sum(dt ~= hours(1)), sum(dt == 0), sum(isnan(F.ptf_usd)));

donem = {'2024', datetime(2024,1,1), datetime(2025,1,1); ...
         '2025', datetime(2025,1,1), datetime(2026,1,1); ...
         'Son 12 ay (Kas25-Eki26)', datetime(2025,11,1), datetime(2026,11,1)};
for k = 1:size(donem,1)
    idx = F.zaman >= donem{k,2} & F.zaman < donem{k,3};
    D = F(idx,:);
    g = dateshift(D.zaman, 'start', 'day');
    ug = unique(g);
    fark = zeros(size(ug));
    for j = 1:numel(ug)
        pg = D.ptf_usd(g == ug(j));
        s = sort(pg);
        fark(j) = mean(s(end-3:end)) - mean(s(1:4));  % en pahalı 4 saat - en ucuz 4 saat
    end
    prof = zeros(24,1);
    for h = 0:23, prof(h+1) = mean(D.ptf_usd(hour(D.zaman) == h)); end
    fprintf('\n%s: n=%d ort %.2f $/MWh (%.0f TL/MWh), sifir saat %d, gunluk 4s fark ort %.1f medyan %.1f\n', ...
        donem{k,1}, height(D), mean(D.ptf_usd), mean(D.ptf_tl), sum(D.ptf_tl < 0.01), mean(fark), median(fark));
    fprintf('Saatlik profil $/MWh: '); fprintf('%.0f ', prof); fprintf('\n');
    for m = 1:12
        M = D(month(D.zaman) == m, :);
        ogle = mean(M.ptf_usd(hour(M.zaman) >= 10 & hour(M.zaman) <= 15));
        aksam = mean(M.ptf_usd(hour(M.zaman) >= 18 & hour(M.zaman) <= 22));
        fprintf('  Ay %2d: ort %5.1f  ogle(10-15) %5.1f  aksam(18-22) %5.1f\n', m, mean(M.ptf_usd), ogle, aksam);
    end
end
