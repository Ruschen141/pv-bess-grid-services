function s = bess_kural_yil(Pac, ptf, P_b, E_b, SOH, P_bag, b)
%BESS_KURAL_YIL Optimizasyon kullanmayan basit işletme kuralı (karşılaştırma için).
%   Her gün, GES'in ürettiği saatlerin en ucuzlarında şarj, günün en pahalı
%   saatlerinde deşarj edilir. Bağlantı sınırını aşan üretim her zaman şarja
%   yönlendirilir. Beklenen fark yaşlanma maliyetini karşılamıyorsa o gün
%   fiyat için işlem yapılmaz.

n = numel(Pac);
N = 24;
g = zeros(n,1); c = g; d = g; k = g; e = g;
Emin = b.soc_min * E_b * SOH;
Emax = b.soc_max * E_b * SOH;
E_kul = Emax - Emin;
n_c = ceil(E_kul / (b.eta_c * P_b));
n_d = ceil(E_kul * b.eta_d / P_b);

e_s = Emin;
for gun = 1:floor(n/N)
    i = (gun-1)*N + (1:N);
    pv = Pac(i); lam = ptf(i);

    [~, sira_d] = sort(lam, 'descend');
    saat_d = sira_d(1:min(n_d, N));
    uretim = find(pv > 0);
    [~, sira_c] = sort(lam(uretim), 'ascend');
    saat_c = uretim(sira_c(1:min(n_c, numel(uretim))));
    % Aynı saat iki listede olamaz
    ortak = intersect(saat_c, saat_d);
    saat_c = setdiff(saat_c, ortak);
    saat_d = setdiff(saat_d, ortak);

    karli = ~isempty(saat_c) && ~isempty(saat_d) && ...
        (mean(lam(saat_d))*b.eta_rt - mean(lam(saat_c)) > b.c_deg);

    for t = 1:N
        j = i(t);
        fazla = max(pv(t) - P_bag, 0);
        e_kalan = Emin + (1-b.sigma)*(e_s - Emin);   % öz deşarj sonrası enerji
        oda = (Emax - e_kalan) / b.eta_c;
        pay = (e_kalan - Emin) * b.eta_d;
        cs = 0; ds = 0;
        if fazla > 0
            cs = min([fazla, P_b, oda]);
        end
        if karli && ismember(t, saat_c)
            cs = min([pv(t), P_b, oda]);
        elseif karli && ismember(t, saat_d) && fazla == 0
            ds = min([P_b, pay, P_bag - pv(t)]);
        end
        cs = max(cs, 0); ds = max(ds, 0);
        kirp = max(pv(t) - cs - P_bag + ds, 0);
        c(j) = cs; d(j) = ds; k(j) = kirp;
        g(j) = pv(t) - kirp - cs + ds;
        e_s = e_kalan + b.eta_c*cs - ds/b.eta_d;
        e(j) = e_s;
    end
end
s = struct('g',g,'c',c,'d',d,'k',k,'e',e);
end
