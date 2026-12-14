function s = bess_lp_tam(Pac, ptf, P_b, E_b, SOH, P_bag, b)
%BESS_LP_TAM Tüm yılın fiyatları baştan biliniyormuş gibi tek LP (üst sınır).
%   Gerçekte ulaşılamaz. Günlük LP'nin ne kadar geride kaldığını göstermek için
%   kullanılır. Karar değişkenleri ve kısıtlar bess_lp_yil ile aynıdır.
n = numel(Pac);
Emin = b.soc_min * E_b * SOH + b.E_alt;
Emax = b.soc_max * E_b * SOH - b.E_ust;
ec = b.eta_c; ed = b.eta_d; sg = b.sigma;
I = speye(n); O = sparse(n,n);
A = [-I  I -I  O;
      I -I  I  O];
L = speye(n) - (1-sg)*spdiags(ones(n,1), -1, n, n);
Aeq = [-ec*I  (1/ed)*I  O  L];
beq = sg*Emin*ones(n,1); beq(1) = beq(1) + (1-sg)*Emin;
lb = [zeros(3*n,1); Emin*ones(n,1)];
ub = [P_b*ones(2*n,1); Pac(:); Emax*ones(n,1)];
f = [ptf; b.c_deg - ptf; ptf + 0.01; zeros(n,1)];
opt = optimoptions('linprog', 'Display', 'off', 'Algorithm', 'dual-simplex-highs');
[x, ~, durum] = linprog(f, A, [P_bag - Pac; Pac], Aeq, beq, lb, ub, opt);
if durum ~= 1
    error('bess_lp_tam:cozum', 'Yillik LP cozulemedi (durum %d).', durum);
end
c = x(1:n); d = x(n+1:2*n); k = x(2*n+1:3*n); e = x(3*n+1:4*n);
s = struct('g', Pac - k - c + d, 'c', c, 'd', d, 'k', k, 'e', e);
end
