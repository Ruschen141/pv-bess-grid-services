function s = bess_lp_yil(Pac, ptf, P_b, E_b, SOH, P_bag, b)
%BESS_LP_YIL Depolamalı GES'in gün öncesi fiyatlarla günlük doğrusal programı.
%   Her gün için, ertesi günün PTF'si ve GES üretimi bilinirken 24 saatlik
%   gelir enbüyüklenir. Gün sonu enerjisi ertesi güne devreder. Şebekeden
%   şarj yoktur (g >= 0), batarya yalnız GES üretimiyle dolar.
%
%   Girdi: Pac [MW], ptf [$/MWh] (8760x1), P_b [MW], E_b [MWh], SOH [-], P_bag [MW]
%   Çıktı: g şebekeye satış, c şarj, d deşarj, k kırpma [MW]; e enerji [MWh]
%
%   Karar değişkenleri x = [c; d; k; e], her biri 24 elemanlı.
%     Gelir  = sum( ptf .* (Pac - k - c + d) )
%     Amaç   = min sum( ptf.*(c + k) + (c_deg - ptf).*d )
%   c_deg, bir MWh deşarjın yaşlanma maliyetidir. Fiyat farkı bunu karşılamayan
%   günlerde gereksiz çevrim yapılmasını önler.

n = numel(Pac);
N = 24;
g = zeros(n,1); c = g; d = g; k = g; e = g;

% PFK için ayrılan enerji (b.E_alt, b.E_ust) arbitraj penceresini daraltır
Emin = b.soc_min * E_b * SOH + b.E_alt;
Emax = b.soc_max * E_b * SOH - b.E_ust;
ec = b.eta_c; ed = b.eta_d; sg = b.sigma;

I = speye(N); O = sparse(N,N);
% g <= P_bag  ->  -c + d - k <= P_bag - Pac
% g >= 0      ->   c - d + k <= Pac
A = [-I  I -I  O;
      I -I  I  O];
% Enerji dengesi: e(t) - (1-sg)*e(t-1) - ec*c(t) + d(t)/ed = 0
L = speye(N) - (1-sg)*spdiags(ones(N,1), -1, N, N);
Aeq = [-ec*I  (1/ed)*I  O  L];

lb = [zeros(3*N,1); Emin*ones(N,1)];
ub = [P_b*ones(2*N,1); zeros(N,1); Emax*ones(N,1)];
opt = optimoptions('linprog', 'Display', 'off', 'Algorithm', 'dual-simplex-highs');

e0 = Emin;
for gun = 1:floor(n/N)
    i = (gun-1)*N + (1:N);
    pv = Pac(i);  lam = ptf(i);
    f = [lam; b.c_deg - lam; lam + 0.01; zeros(N,1)];
    bu = [P_bag - pv; pv];
    % Öz deşarj yalnız kullanılabilir enerjiye (e - Emin) uygulanır; aksi halde
    % boş bataryada gece e < Emin olur ve problem çözümsüzleşir.
    beq = sg*Emin*ones(N,1); beq(1) = beq(1) + (1-sg)*e0;
    ub(2*N+1:3*N) = pv;
    [x, ~, durum] = linprog(f, A, bu, Aeq, beq, lb, ub, opt);
    if durum ~= 1
        error('bess_lp_yil:cozum', 'Gun %d icin LP cozulemedi (durum %d).', gun, durum);
    end
    c(i) = x(1:N); d(i) = x(N+1:2*N); k(i) = x(2*N+1:3*N); e(i) = x(3*N+1:4*N);
    g(i) = pv - k(i) - c(i) + d(i);
    e0 = e(i(end));
end
s = struct('g',g,'c',c,'d',d,'k',k,'e',e);
end
