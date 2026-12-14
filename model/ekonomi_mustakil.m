function r = ekonomi_mustakil(G, f, P_b, E_b, p)
%EKONOMI_MUSTAKIL Müstakil bataryanın ömür boyu nakit akışı.
%   G : izgara_kos çıktısı. G.R_arb(i,j) gibi alanlar i. fiyat çarpanı ve
%       j. SOH (1 = yeni, 2 = SOH_son) içindir.
%   f : yıllık yan hizmet fiyat çarpanı izi (N x 1). G.m aralığında olmalıdır.
%   Yıllık değerler çarpana ve SOH'a göre doğrusal aradeğerlenir.
e = p.eko; b = p.bess; N = e.omur;
C_b   = (e.c_bess_E*E_b + (e.c_bess_P + p.mus.c_bag)*P_b) * 1e3;
C_yen = e.yenileme * e.c_bess_E * E_b * 1e3;
OM    = e.om_bess * C_b;
TS    = p.mus.k_tarife * p.mus.sabit * P_b;   % sabit iletim bedeli [$/yıl]

R_arb = zeros(N,1); R_p = R_arb; R_s = R_arb; K = R_arb; yen = R_arb; SOH = R_arb; D = R_arb;
sh = 1;
for k = 1:N
    SOH(k) = sh;
    a = (1 - sh) / (1 - b.SOH_son);
    R_arb(k) = ara(G.R_arb, G.m, f(k), a);
    R_p(k)   = ara(G.R_p,   G.m, f(k), a);
    R_s(k)   = ara(G.R_s,   G.m, f(k), a);
    K(k)     = ara(G.K,     G.m, f(k), a);
    D(k)     = ara(G.D,     G.m, f(k), a);
    Dy       = ara(G.D_yedek, G.m, f(k), a);
    efc = (D(k) + Dy) / b.eta_d / E_b;
    sh = sh - b.a_tak - (0.2/b.N_omur)*efc;
    if sh < b.SOH_son && k < N
        yen(k) = C_yen;
        sh = 1;
    end
end

CF = R_arb + R_p + R_s - K - OM - TS - yen;
t = (1:N)';
df = (1 + e.r).^(-t);
r.C_b = C_b;
r.NPV = -C_b + sum(CF.*df);
r.IRR = ic_verim(-C_b, CF);
r.geri_odeme = geri_odeme(C_b, CF);
r.PV_arb = sum(R_arb.*df); r.PV_p = sum(R_p.*df); r.PV_s = sum(R_s.*df);
r.PV_gider = sum((K + OM + TS + yen).*df);
r.FAVOK1 = R_arb(1) + R_p(1) + R_s(1) - K(1) - OM - TS;   % ilk yıl, yenileme öncesi
r.CF = CF; r.SOH = SOH; r.yen = yen; r.n_yen = sum(yen > 0);
r.R1 = [R_arb(1) R_p(1) R_s(1)];
end

function v = ara(M, m, f, a)
% Çarpana göre aradeğerle, sonra SOH'a göre karıştır
if numel(m) == 1
    x = M(1,:);
else
    x = interp1(m(:), M, f);
end
v = (1-a)*x(1) + a*x(2);
end

function v = ic_verim(C0, CF)
t = (1:numel(CF))';
g = @(r) C0 + sum(CF .* (1+r).^(-t));
if g(-0.5) * g(5) > 0
    v = NaN;
else
    v = fzero(g, [-0.5 5]);
end
end

function g = geri_odeme(C0, CF)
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
