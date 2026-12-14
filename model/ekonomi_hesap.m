function r = ekonomi_hesap(y, p)
%EKONOMI_HESAP Depolamalı GES'in ömür boyu nakit akışı ve göstergeleri.
%   y alanları (1. yıl değerleri):
%     P_dc [MWp], P_b [MW], E_b [MWh]
%     R0, E0     : yalnız GES geliri [$], satılan enerji [MWh]
%     R1, E1, D1 : SOH = 1 iken toplam gelir, satış, deşarj [MWh]
%     R2, E2, D2 : SOH = SOH_son iken aynı büyüklükler
%   Batarya geliri, SOH'a göre bu iki nokta arasında doğrusal değişir.
%   İsteğe bağlı PFK alanları:
%     R_pfk [$/yıl], f_pfk (N x 1, fiyat izi), D_pfk [MWh/yıl deşarj], K_pfk [$/yıl kayıp]
e = p.eko; b = p.bess; N = e.omur; t = (1:N)';

if ~isfield(y, 'R_pfk'), y.R_pfk = 0; end
if ~isfield(y, 'f_pfk'), y.f_pfk = ones(N,1); end
if ~isfield(y, 'D_pfk'), y.D_pfk = 0; end
if ~isfield(y, 'K_pfk'), y.K_pfk = 0; end

C_pv  = e.c_pv * y.P_dc * 1e3;
C_b   = (e.c_bess_E*y.E_b + e.c_bess_P*y.P_b) * 1e3;
C_yen = e.yenileme * e.c_bess_E * y.E_b * 1e3;
pvf   = (1 - p.pv.yaslanma).^(t-1);

% SOH izi ve modül yenileme
SOH = ones(N,1); dR = zeros(N,1); dE = dR; D = dR; yenile = dR;
sh = 1;
for k = 1:N
    SOH(k) = sh;
    if y.E_b > 0
        a = (1 - sh) / (1 - b.SOH_son);
        dR(k) = ((1-a)*(y.R1 - y.R0) + a*(y.R2 - y.R0)) * pvf(k);
        dE(k) = ((1-a)*(y.E1 - y.E0) + a*(y.E2 - y.E0)) * pvf(k);
        D(k)  = ((1-a)*y.D1 + a*y.D2) * pvf(k);
        efc   = (D(k) + y.D_pfk) / b.eta_d / y.E_b;
        sh    = sh - b.a_tak - (0.2/b.N_omur)*efc;
        if sh < b.SOH_son && k < N
            yenile(k) = C_yen;
            sh = 1;
        end
    end
end

% Yıllık nakit akışı
R_pv  = y.R0 * pvf;
E_pv  = y.E0 * pvf;
OM_pv = e.om_pv * y.P_dc * 1e3 * ones(N,1);
OM_b  = e.om_bess * C_b * ones(N,1);
den_pv= e.dengesizlik * E_pv;
den_d = e.dengesizlik * dE;
R_pfk = y.R_pfk * y.f_pfk;
% İletim bedelleri: bağlantı gücü üzerinden sabit, verilen enerji üzerinden değişken
TS_pv = p.tarife.g_sabit * p.pv.P_bag * ones(N,1);
TE_pv = p.tarife.g_enerji * E_pv;
TE_d  = p.tarife.g_enerji * dE;

CF_pv = R_pv - OM_pv - den_pv - TS_pv - TE_pv;
CF_b  = dR + R_pfk - y.K_pfk - OM_b - den_d - TE_d - yenile;

df = (1 + e.r).^(-t);
r.NPV_pv     = -C_pv + sum(CF_pv .* df);
r.dNPV       = -C_b  + sum(CF_b  .* df);
r.NPV_toplam = r.NPV_pv + r.dNPV;
r.IRR_pv     = ic_verim(-C_pv, CF_pv);
r.IRR_toplam = ic_verim(-C_pv - C_b, CF_pv + CF_b);
r.IRR_b      = ic_verim(-C_b, CF_b);
r.geri_odeme = geri_odeme(C_pv + C_b, CF_pv + CF_b);
r.geri_odeme_b = geri_odeme(C_b, CF_b);

% Birim maliyetler
r.LCOE_pv = (C_pv + sum((OM_pv + TS_pv + TE_pv) .* df)) / sum(E_pv .* df);
if y.E_b > 0 && sum(D) > 0
    r.LCOS = (C_b + sum((OM_b + yenile) .* df)) / sum(D .* df);
else
    r.LCOS = NaN;
end

% Başabaş batarya maliyeti: dNPV = 0 yapan c_bess_E (P bileşeni sabit).
% Yatırım, İB ve yenileme c_E ile doğrusal değiştiği için kapalı çözüm vardır.
if y.E_b > 0
    A = sum((dR + R_pfk - y.K_pfk - den_d - TE_d) .* df);  % c_E'den bağımsız
    B = (e.c_bess_P*y.P_b*1e3) * (1 + e.om_bess*sum(df));  % P bileşeni
    n_yen = sum((yenile > 0) .* df);
    C = y.E_b*1e3 * (1 + e.om_bess*sum(df) + e.yenileme*n_yen); % c_E başına
    r.c_basabas = (A - B) / C;
else
    r.c_basabas = NaN;
end

r.C_pv = C_pv; r.C_b = C_b; r.sum_df = sum(df);
r.SOH = SOH; r.yenile = yenile; r.CF_pv = CF_pv; r.CF_b = CF_b;
r.dR = dR; r.D = D; r.R_pv = R_pv; r.E_pv = E_pv; r.R_pfk = R_pfk;
r.n_yenileme = sum(yenile > 0);
if y.E_b > 0
    r.efc_1 = (y.D1 + y.D_pfk) / b.eta_d / y.E_b;
else
    r.efc_1 = 0;
end
end

function v = ic_verim(C0, CF)
% İç verim oranı. Çözüm yoksa NaN döner.
t = (1:numel(CF))';
f = @(r) C0 + sum(CF .* (1+r).^(-t));
if f(-0.5) * f(1) > 0
    v = NaN;
else
    v = fzero(f, [-0.5 1]);
end
end

function g = geri_odeme(C0, CF)
% Basit (iskontosuz) geri ödeme süresi [yıl]. Ömür içinde olmuyorsa Inf.
top = cumsum(CF);
i = find(top >= C0, 1);
if isempty(i)
    g = Inf;
elseif i == 1
    g = C0 / CF(1);
else
    g = (i-1) + (C0 - top(i-1)) / CF(i);
end
end
