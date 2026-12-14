function s = pv_model(G, Ta, WS, pv)
%PV_MODEL Saatlik ışınım ve sıcaklıktan GES AC çıkış gücünü hesaplar.
%   G  : dizi düzlemi ışınımı [W/m2]
%   Ta : ortam sıcaklığı [°C]
%   WS : rüzgâr hızı [m/s]
%   pv : parametreler().pv
%
%   Çıktılar: P_dc ve P_ac [MW] (P_ac, evirici sınırı ve AC kayıplarından
%   sonraki güçtür), T_h hücre sıcaklığı [°C].

% Hücre sıcaklığı (Faiman)
s.T_h = Ta + G ./ (pv.U0 + pv.U1 .* WS);

% DC güç
s.P_dc = pv.P_dc .* (G ./ 1000) .* (1 + pv.gamma .* (s.T_h - 25)) .* pv.k_opt .* pv.k_dc;
s.P_dc = max(s.P_dc, 0);

% Evirici: DC giriş gücünden kayıp polinomu çözülür
x_dc = s.P_dc ./ pv.P_inv;                 % girişe göre yüklenme
k = pv.inv_k;
kayip = k(1) + k(2).*x_dc + k(3).*x_dc.^2; % evirici girişi üzerinden yaklaşık kayıp
P_inv_cikis = pv.P_inv .* max(x_dc - kayip, 0);
P_inv_cikis(s.P_dc <= 0) = 0;

% AC kayıpları ve evirici sınırı
s.P_ac = min(P_inv_cikis, pv.P_inv) .* pv.k_ac;
end
