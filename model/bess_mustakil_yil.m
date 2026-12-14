function s = bess_mustakil_yil(lam, pp, ps, P_b, E_b, SOH, b, mus, m, mod, ufuk)
%BESS_MUSTAKIL_YIL Müstakil bataryanın arbitraj + PFK + SFK ortak optimizasyonu.
%   Batarya GES'ten bağımsızdır: kendi ölçümü vardır, şebekeden şarj olabilir.
%   Fiyatlar veri kabul edilir (fiyat alıcı): bataryanın kendisi fiyatı değiştirmez.
%
%   lam : PTF [$/MWh], pp, ps : PFK, SFK kapasite fiyatı [$/MW-saat] (8760x1)
%   m   : yan hizmet fiyat çarpanı (doygunluk senaryoları için)
%   mod : yapı; arb, pfk, sfk mantıksal alanları hangi gelirlerin açık olduğunu seçer
%   ufuk: 'gun' (varsayılan, gün öncesi bilgi) veya 'yil' (tüm yıl biliniyor, üst sınır)
%
%   Karar değişkenleri x = [c; d; rp; rs; e], her biri N elemanlı.
%     Amaç: min sum( (lam+b_c).*c + (c_deg+b_d-lam).*d - net_p.*rp - net_s.*rs )
%   Rezerv hem yukarı hem aşağı yönlüdür. Bu yüzden hem güçte hem enerjide iki
%   yönlü pay bırakılır. Rezervin net enerjisi sıfır kabul edilir; yalnız
%   kayıp, aşınma ve iletim bedeli kapasite fiyatından düşülür.
%
%   TEİAŞ teknik kriterlerinin (30.12.2024) modele girişi:
%     Md. 7/1-i  : PFK için E*SOH >= 1,25 rp
%     Md. 8/1-g  : SFK için E*SOH >= 2,25 rs
%     Md. 7/1-g, 8/3 : enerji her iki yönde emre amade; toplam payın yarısı yön başına
%     Md. 10/2   : taahhüt edilen güç ve enerji arbitrajda kullanılamaz
%     Md. 10/3   : aynı saatte hem PFK hem SFK verilemez
%     Md. 8/2    : ardışık saatlik SFK teklifi verilemez
%   Son iki kural ikili karar gerektirir. Hangi saatlerin SFK olacağı önce fiyatlara
%   göre seçilir, geri kalanı LP çözer. Blok teklif modellenmemiştir: enerji/güç
%   oranı 2,25 saate kadar blok ek gelir getirmez, daha uzun sürelerde sonuç
%   muhafazakârdır.
if nargin < 11, ufuk = 'gun'; end
n = numel(lam);
if strcmp(ufuk, 'yil'), N = n; else, N = 24; end

Emin = b.soc_min * E_b * SOH;
Emax = b.soc_max * E_b * SOH;
yedek_var = mod.pfk || mod.sfk;
ec = b.eta_c; ed = b.eta_d; sg = b.sigma;
b_c = mus.k_tarife * mus.bedel_c;
b_d = mus.k_tarife * mus.bedel_d;

% Bir MW-saat rezervin kayıp, aşınma ve iletim bedeli maliyeti [$/MW-saat]
bir_mwh = b.c_deg + (1/b.eta_rt - 1) * mean(lam) + b_d + b_c/b.eta_rt;
net_p = m * pp * mus.A - mus.u_p/2 * bir_mwh;
net_s = m * ps * mus.A - mus.u_s/2 * bir_mwh;

% Saat başına ulaşılabilecek en büyük rezerv
pen = Emax - Emin;
Rp = min([P_b, E_b*SOH/mus.ER_p, pen/(mus.tau_p*(1/ed + ec))]);
Rs = min([P_b, E_b*SOH/mus.ER_s, pen/(mus.tau_s*(1/ed + ec))]);
if mod.sfk
    sfk_saat = ardisik_olmayan(Rs*net_s - mod.pfk*Rp*max(net_p, 0));
else
    sfk_saat = false(n, 1);
end
ub_p = P_b * mod.pfk * double(~sfk_saat);
ub_s = P_b * mod.sfk * double(sfk_saat);

% Gün sonu hedefi: tam rezervin iki yönlü enerji penceresinin ortası. Verim yüzünden
% yukarı yön payı daha büyüktür, hedef bu kadar yukarı kayar.
if mod.pfk
    kay = mus.tau_p * Rp * (1/ed - ec) / 2;
elseif mod.sfk
    kay = mus.tau_s * Rs * (1/ed - ec) / 2;
else
    kay = 0;
end
E_orta = (Emin + Emax)/2 + kay;

I = speye(N); O = sparse(N, N);
S = spdiags(ones(N,1), -1, N, N);        % e(t-1) için kaydırma
L = I - (1-sg)*S;
Tu = mus.tau_p/ed * I;  Tus = mus.tau_s/ed * I;   % yukarı yön enerji payı
Td = mus.tau_p*ec * I;  Tds = mus.tau_s*ec * I;   % aşağı yön enerji payı
A = [ O  I  I   I    O;      % d + rp + rs <= P_b
      I  O  I   I    O;      % c + rp + rs <= P_b
      O  O  Tu  Tus -I;      % saat sonunda yukarı yön payı
      O  O  Tu  Tus -S;      % saat başında yukarı yön payı
      O  O  Td  Tds  I;      % saat sonunda aşağı yön payı
      O  O  Td  Tds  S;      % saat başında aşağı yön payı
      O  O  mus.ER_p*I  mus.ER_s*I  O];  % enerji/rezerv oranı
Aeq = [-ec*I  (1/ed)*I  O  O  L];
if yedek_var
    % Yedek sağlarken SOC'nin ortada kalması gerekir: gün ortada biter
    Aeq = [Aeq; sparse(1, 5*N, 1, 1, 5*N)];
end
lb = [zeros(4*N,1); Emin*ones(N,1)];
% Arbitraj kapalıyken de öz deşarjı telafi edecek kadar şarja izin verilir,
% yoksa gün sonu enerji hedefine dönülemez.
c_ust = max(mod.arb, 0.05) * P_b;
opt = optimoptions('linprog', 'Display', 'off', 'Algorithm', 'dual-simplex-highs');

c = zeros(n,1); d = c; rp = c; rs = c; e = c;
if yedek_var, e0 = E_orta; else, e0 = Emin; end
for g = 1:floor(n/N)
    i = (g-1)*N + (1:N);
    f = [lam(i) + b_c; b.c_deg + b_d - lam(i); -net_p(i); -net_s(i); zeros(N,1)];
    bu = [P_b*ones(2*N,1); -Emin*ones(N,1); -Emin*ones(N,1); Emax*ones(N,1); Emax*ones(N,1); ...
          (E_b*SOH)*ones(N,1)];
    % Başlangıç enerjisi sabit olduğu için ilk saatin kısıtları sağ tarafa geçer
    bu(3*N+1) = e0 - Emin;
    bu(5*N+1) = Emax - e0;
    beq = sg*Emin*ones(N,1); beq(1) = beq(1) + (1-sg)*e0;
    if yedek_var, beq = [beq; E_orta]; end %#ok<AGROW>
    ub = [c_ust*ones(N,1); P_b*mod.arb*ones(N,1); ub_p(i); ub_s(i); Emax*ones(N,1)];
    [x, ~, durum] = linprog(f, A, bu, Aeq, beq, lb, ub, opt);
    if durum ~= 1
        error('bess_mustakil_yil:cozum', 'Gun %d LP cozulemedi (durum %d).', g, durum);
    end
    c(i) = x(1:N); d(i) = x(N+1:2*N); rp(i) = x(2*N+1:3*N); rs(i) = x(3*N+1:4*N); e(i) = x(4*N+1:5*N);
    e0 = e(i(end));
end

% Yıllık özet
s.c = c; s.d = d; s.rp = rp; s.rs = rs; s.e = e; s.sfk_saat = sfk_saat;
s.R_arb = sum(lam.*(d - c)) - b_c*sum(c) - b_d*sum(d);
s.R_p = sum(m*pp*mus.A.*rp);
s.R_s = sum(m*ps*mus.A.*rs);
s.H_p = sum(rp); s.H_s = sum(rs);
s.D = sum(d); s.C = sum(c);
s.D_yedek = mus.u_p/2*s.H_p + mus.u_s/2*s.H_s;           % rezervden gelen deşarj [MWh]
s.K_yedek = s.D_yedek * ((1/b.eta_rt - 1) * mean(lam) + b_d + b_c/b.eta_rt);  % kayıp + iletim [$]
end

function sec = ardisik_olmayan(w)
% Yan yana iki saat seçmeden toplam ağırlığı enbüyükleyen saatleri bulur.
n = numel(w);
w = max(w(:), 0);
al = zeros(n,1); gec = zeros(n,1);
al(1) = w(1);
for t = 2:n
    al(t) = gec(t-1) + w(t);
    gec(t) = max(al(t-1), gec(t-1));
end
sec = false(n,1);
secili = al(n) > gec(n);
for t = n:-1:1
    if secili
        sec(t) = true;
        secili = false;
    elseif t > 1
        secili = al(t-1) > gec(t-1);
    end
end
end
