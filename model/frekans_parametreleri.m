function c = frekans_parametreleri(s_pv, P_b, H_b, dP_MW)
%FREKANS_PARAMETRELERI Simulink frekans modelinin değişkenleri (birim değer).
%   s_pv : GES payı (0-1), devredeki senkron üretimi ve ataleti aynı oranda azaltır
%   P_b  : batarya gücü [MW]
%   H_b  : bataryanın sanal atalet sabiti [s] (P_b tabanında), 0 ise yalnız droop
%   dP_MW: ani güç açığı [MW]
%
%   Sistem, dersteki 154 kV çalışmasının üç santralinden oluşan bölgesel bir
%   eşdeğerdir: kömür, doğalgaz kombine çevrim ve HES, her biri 350 MW.

c.S_b = 1050;           % sistem tabanı [MW]
c.f0  = 50;             % [Hz]
c.s_pv = s_pv;

% Atalet: H_i * S_i / S_b (S ve H değerleri ders çalışmasından)
c.S = [450 448 400];    % MVA: kömür, gaz, HES
c.H = [3.5 3.0 4.0];    % s
c.H0 = sum(c.H .* c.S) / c.S_b;
c.Heq = c.H0 * (1 - s_pv);
c.D = 1.0;              % yük sönümü [pu/pu]

% Üniteler: tabanı kendi 350 MW'ı, sistem tabanına a_i ile geçer
c.a = (350 / c.S_b) * (1 - s_pv);   % her santralin payı
c.R = 0.05;             % hız düşümü
c.r_max = 0.10;         % primer rezerv sınırı [pu, ünite tabanı]

% Kömür: ara ısıtmalı buhar türbini
c.k.Tg = 0.2; c.k.Tch = 0.3; c.k.Trh = 7.0; c.k.Fhp = 0.3;
% Doğalgaz kombine çevrim: gaz türbini + buhar kısmı
c.g.Tg = 0.05; c.g.Tf = 0.4; c.g.Ts = 10.0; c.g.Fgt = 0.67;
% HES: geçici hız düşümlü regülatör + su sütunu
c.h.Tg = 0.2; c.h.Tr = 5.0; c.h.Rt = 0.38; c.h.Tw = 1.0;

% Batarya kontrolü
c.P_b  = P_b;
c.Pb_pu = max(P_b, 1e-6) / c.S_b;
c.H_b  = H_b;
c.Tm   = 0.05;          % frekans ölçüm filtresi [s]
c.Tp   = 0.10;          % PCS tepki gecikmesi [s]
c.db   = 0.010 / c.f0;  % ölü bant (10 mHz, TEİAŞ teknik kriterleri Md. 7/1-f) [pu]
c.df_tam = 0.20 / c.f0; % tam güce ulaşılan sapma (200 mHz) [pu]
if P_b > 0
    c.Kf = c.Pb_pu / (c.df_tam - c.db);  % droop kazancı: 200 mHz'de tam güç
    c.Kh = 2 * H_b * c.Pb_pu;            % sanal atalet kazancı
else
    c.Kf = 0; c.Kh = 0;
end

% Olay
c.t_olay = 1.0;
c.dP = dP_MW / c.S_b;
end
