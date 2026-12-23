%% pcb_case_temps_parametric_script_WITH_WALLS.m
% This script estimates steady-state component case temperatures on the PCB
% using a zone-by-zone thermal resistance model.
%
% Main thermal paths included:
%   1) Component case -> internal air
%   2) Component case -> PCB through contact/interface resistance
%   3) PCB -> side walls through in-plane conduction
%   4) Side walls -> ambient through wall convection
%   5) PCB -> internal air by convection (optional)
%
% Each flow zone is solved independently after the air temperature entering
% that zone is determined from an energy balance along the airflow path.
%
% Unknowns in each zone:
%   - One board temperature Tb_zone
%   - One case temperature Tc for each component located in that zone
%
% Assumptions:
%   - Steady state
%   - Lumped temperatures within each component case
%   - One representative board temperature per zone
%   - Air temperature rises progressively from zone to zone
%   - Linear thermal resistance network

clear; clc;

%% ------------------------------------------------------------------------
% 0) Airflow rate
% Convert the given volumetric flow rate from cfm to m^3/s.
%% ------------------------------------------------------------------------
Vdot_cfm = 32.8;
cfm_to_m3s = 0.00047194745;
Vdot = Vdot_cfm * cfm_to_m3s;

Tin = 45; % [C] inlet air temperature entering the first zone in the flow path

%% ------------------------------------------------------------------------
% 0b) Air properties at 45 C
% Air density is computed using the ideal gas law.
% These properties are then used to obtain the air mass flow rate.
%% ------------------------------------------------------------------------
air.k   = 0.02699;      % [W/m-K] thermal conductivity of air
air.cp  = 1007;         % [J/kg-K] specific heat of air
air.M   = 0.028966;     % [kg/mol] molar mass of air
air.mu  = 1.941e-5;     % [kg/m-s] dynamic viscosity of air
p_atm   = 101325;       % [Pa] atmospheric pressure
T_K     = Tin + 273.15; % [K] inlet temperature in Kelvin
R_u     = 8.314462618;  % [J/mol-K] universal gas constant

rho_air = p_atm * air.M / (R_u * T_K);  % [kg/m^3] air density
mdot    = rho_air * Vdot;               % [kg/s] air mass flow rate
cp_air  = air.cp;

%% ------------------------------------------------------------------------
% 1) Zone lengths along the flow direction
% The board is divided into five zones, each with its own local heat input
% and local board temperature.
%% ------------------------------------------------------------------------
y1 = 0.02369;
y2 = 0.0159;
y3 = 0.06485;
y4 = 0.02344;
y5 = 0.0357;
y  = y1 + y2 + y3 + y4 + y5;

%% ------------------------------------------------------------------------
% 1b) PCB and enclosure geometry used in the wall-cooling model
%
% W_board  : board width between the two side walls
% t_board  : PCB thickness
% H_case   : internal case height used to estimate side-wall area
%
% The board can reject heat laterally to the side walls through in-plane
% conduction, and the walls then reject heat by convection.
%% ------------------------------------------------------------------------
W_board  = 0.13115;  % [m] board width between side walls
t_board  = 0.00167;  % [m] PCB thickness
H_case   = 0.05;     % [m] internal case height

% Effective in-plane thermal conductivity of the PCB
k_inplane = 35.143;  % [W/m-K]

% External convection at the side walls
h_wall = 10;         % [W/m^2-K] wall convection coefficient
T_amb_wall = Tin;    % [C] reference ambient temperature outside the wall

% Optional PCB-to-internal-air convection
% Set h_board_air = 0 to remove this path
h_board_air = 20;    % [W/m^2-K]

%% ------------------------------------------------------------------------
% 2) Total component and PCB power dissipation
% Values below are for the full board. Later, the PCB power is distributed
% over the half-board zones according to zone length.
%% ------------------------------------------------------------------------
Q_PCB = 1;

Q1 = 3;
Q2 = 1.4;
Q3 = 16;
Q4 = 0.65;
Q5 = 0.5;

%% ------------------------------------------------------------------------
% 3) Effective component areas for convection to internal air
% These areas are used in the case-to-air thermal resistance:
%
%   R_ca = 1 / (h_air * Aeff)
%% ------------------------------------------------------------------------
Aeff_U1  = 2.91e-4;
Aeff_U2  = 1.153225e-4;
Aeff_U4a = 3.7548e-4;
Aeff_U4b = 3.7548e-4;
Aeff_U5a = 2.016e-4;
Aeff_U5b = 2.016e-4;

%% ------------------------------------------------------------------------
% 4) Convection coefficients from component case to internal air
% These are tuning parameters of the model.
%% ------------------------------------------------------------------------
h_air_U1 = 35;
h_air_U2 = 35;
h_air_U4 = 35;
h_air_U5 = 35;

%% ------------------------------------------------------------------------
% 4b) Thermal contact path from component case to PCB
%
% Acont = contact area between component and board
% h_TIM = effective heat transfer coefficient through the contact/TIM layer
%
% This defines the case-to-board resistance:
%
%   R_cb = 1 / (h_TIM * Acont)
%% ------------------------------------------------------------------------
Acont_U1  = Aeff_U1;
Acont_U2  = Aeff_U2;
Acont_U4a = Aeff_U4a;
Acont_U4b = Aeff_U4b;
Acont_U5a = Aeff_U5a;
Acont_U5b = Aeff_U5b;

h_TIM_U1 = 600;   % [W/m^2-K]
h_TIM_U2 = 600;
h_TIM_U4 = 600;
h_TIM_U5 = 600;

%% ------------------------------------------------------------------------
% 4c) Heatsink thermal model for U3
%
% For U3, the case-to-air path is not modeled as direct convection.
% Instead, it is modeled as:
%
%   case -> heatsink base/contact -> heatsink -> internal air
%
% The resulting resistance is:
%
%   R_hs_total = R_cs_hs + R_sa_hs
%
% where:
%   R_cs_hs = case-to-sink contact resistance
%   R_sa_hs = sink-to-air resistance
%% ------------------------------------------------------------------------
h_TIM_U3 = 3000;               % [W/m^2-K] case-to-sink contact coefficient
A_contact_U3 = (0.0505)*(0.0505);

h_hs = 50;                     % [W/m^2-K] heatsink-to-air coefficient

hs.k_solid = 205;              % [W/m-K] aluminum conductivity
hs.H_total = 20e-3;
hs.L = 50.5e-3;
hs.W = 50.5e-3;
hs.H_base = 2e-3;
hs.N_fins = 11;
hs.t_fin  = 1e-3;
hs.H_fin  = hs.H_total - hs.H_base;

A_fin_sides = hs.N_fins * 2 * hs.L * hs.H_fin;
A_fin_tips  = hs.N_fins * hs.L * hs.t_fin;
A_base_open = (hs.W - hs.N_fins*hs.t_fin) * hs.L;

m = sqrt( (2*h_hs) / (hs.k_solid * hs.t_fin) );
eta_fin = tanh(m*hs.H_fin) / (m*hs.H_fin);
A_hs_eff = eta_fin * (A_fin_sides + A_fin_tips) + A_base_open;

R_cs_hs = 1/(h_TIM_U3 * A_contact_U3);
R_sa_hs = 1/(h_hs     * A_hs_eff);
R_hs_total = R_cs_hs + R_sa_hs;

%% ------------------------------------------------------------------------
% 5) Distribute PCB dissipation over the half-board zones
% The PCB heat is divided according to the relative length of each zone.
%% ------------------------------------------------------------------------
Qpcb_half = Q_PCB/2;

Qpcb1 = (y1/y) * Qpcb_half;
Qpcb2 = (y2/y) * Qpcb_half;
Qpcb3 = (y3/y) * Qpcb_half;
Qpcb4 = (y4/y) * Qpcb_half;
Qpcb5 = (y5/y) * Qpcb_half;

%% ------------------------------------------------------------------------
% 6) Total heat generation in each zone
%
% Flow order:
%   zone 5 -> zone 3 -> zone 4 -> zone 1 -> zone 2
%
% Each zone receives heat from:
%   - the components physically located in that zone
%   - the PCB share assigned to that zone
%% ------------------------------------------------------------------------
Qz5 = (2*Q5)    + Qpcb5;
Qz3 = (0.5*Q3)  + Qpcb3;
Qz4 = (2*Q4)    + Qpcb4;
Qz1 = (Q1)      + Qpcb1;
Qz2 = (Q2)      + Qpcb2;

%% ------------------------------------------------------------------------
% 7) Air temperature rise along the flow path
%
% For each zone:
%   T_exit = T_inlet + Q_zone / (mdot * cp_air)
%
% The outlet temperature of one zone becomes the inlet temperature of the
% next zone in the flow direction.
%% ------------------------------------------------------------------------
Ti5 = Tin;                    Te5 = Ti5 + Qz5/(mdot*cp_air);
Ti3 = Te5;                    Te3 = Ti3 + Qz3/(mdot*cp_air);
Ti4 = Te3;                    Te4 = Ti4 + Qz4/(mdot*cp_air);
Ti1 = Te4;                    Te1 = Ti1 + Qz1/(mdot*cp_air);
Ti2 = Te1;                    Te2 = Ti2 + Qz2/(mdot*cp_air);

%% ------------------------------------------------------------------------
% Helper function handle for solving one zone
%
% Inputs to each zone solver:
%   Q_list   : vector of component powers in the zone
%   Rca_list : component case-to-air resistances
%   Rcb_list : component case-to-board resistances
%   Qpcb     : PCB heat assigned to the zone
%   Tair     : air temperature entering the zone
%   y_zone   : zone length
%
% Outputs:
%   Tc       : vector of component case temperatures
%   Tb       : board temperature in that zone
%   info     : useful resistance and area values for debugging/reporting
%% ------------------------------------------------------------------------
solve_zone = @(Q_list, Rca_list, Rcb_list, Qpcb, Tair, y_zone) ...
    localSolveZone(Q_list, Rca_list, Rcb_list, Qpcb, Tair, y_zone, ...
                   W_board, t_board, k_inplane, h_wall, H_case, ...
                   h_board_air, T_amb_wall);

%% ------------------------------------------------------------------------
% 8) Solve each zone thermal network
%% ------------------------------------------------------------------------

% ---- Zone 5: two U5 components ----
Q_list  = [Q5; Q5];
Rca_list = [1/(h_air_U5*Aeff_U5a);
            1/(h_air_U5*Aeff_U5b)];
Rcb_list = [1/(h_TIM_U5*Acont_U5a);
            1/(h_TIM_U5*Acont_U5b)];

[Tc5, Tb5, info5] = solve_zone(Q_list, Rca_list, Rcb_list, Qpcb5, Ti5, y5);
Tc_U5a = Tc5(1); Tc_U5b = Tc5(2);

% ---- Zone 3: one U3 component with heatsink path ----
% For U3, the case-to-air path is replaced by the equivalent heatsink path.
Q_list  = [0.5*Q3];
Rca_list = [R_hs_total];
Rcb_list = [1/(h_TIM_U3*A_contact_U3)];

[Tc3, Tb3, info3] = solve_zone(Q_list, Rca_list, Rcb_list, Qpcb3, Ti3, y3);
Tc_U3 = Tc3(1);

% ---- Zone 4: two U4 components ----
Q_list  = [Q4; Q4];
Rca_list = [1/(h_air_U4*Aeff_U4a);
            1/(h_air_U4*Aeff_U4b)];
Rcb_list = [1/(h_TIM_U4*Acont_U4a);
            1/(h_TIM_U4*Acont_U4b)];

[Tc4, Tb4, info4] = solve_zone(Q_list, Rca_list, Rcb_list, Qpcb4, Ti4, y4);
Tc_U4a = Tc4(1); Tc_U4b = Tc4(2);

% ---- Zone 1: one U1 component ----
Q_list  = [Q1];
Rca_list = [1/(h_air_U1*Aeff_U1)];
Rcb_list = [1/(h_TIM_U1*Acont_U1)];

[Tc1, Tb1, info1] = solve_zone(Q_list, Rca_list, Rcb_list, Qpcb1, Ti1, y1);
Tc_U1 = Tc1(1);

% ---- Zone 2: one U2 component ----
Q_list  = [Q2];
Rca_list = [1/(h_air_U2*Aeff_U2)];
Rcb_list = [1/(h_TIM_U2*Acont_U2)];

[Tc2, Tb2, info2] = solve_zone(Q_list, Rca_list, Rcb_list, Qpcb2, Ti2, y2);
Tc_U2 = Tc2(1);

%% ------------------------------------------------------------------------
% 9) Print results
%% ------------------------------------------------------------------------
fprintf('--- Airflow ---\n');
fprintf('Vdot = %.6f m^3/s (%.1f cfm)\n', Vdot, Vdot_cfm);
fprintf('rho_air(ideal gas @1atm) = %.4f kg/m^3\n', rho_air);
fprintf('mdot = %.6f kg/s\n', mdot);
fprintf('Tin  = %.2f C\n\n', Tin);

fprintf('--- Zone air temperatures (inlet -> exit) ---\n');
fprintf('Zone 5: Ti5=%.3f  Te5=%.3f\n', Ti5, Te5);
fprintf('Zone 3: Ti3=%.3f  Te3=%.3f\n', Ti3, Te3);
fprintf('Zone 4: Ti4=%.3f  Te4=%.3f\n', Ti4, Te4);
fprintf('Zone 1: Ti1=%.3f  Te1=%.3f\n', Ti1, Te1);
fprintf('Zone 2: Ti2=%.3f  Te2=%.3f\n\n', Ti2, Te2);

fprintf('--- Component case temperatures ---\n');
fprintf('U5a: Tc=%.3f\n', Tc_U5a);
fprintf('U5b: Tc=%.3f\n', Tc_U5b);
fprintf('U3 (heatsink path + board path): Tc=%.3f\n', Tc_U3);
fprintf('U4a: Tc=%.3f\n', Tc_U4a);
fprintf('U4b: Tc=%.3f\n', Tc_U4b);
fprintf('U1 : Tc=%.3f\n', Tc_U1);
fprintf('U2 : Tc=%.3f\n\n', Tc_U2);

fprintf('--- Board temperatures by zone ---\n');
fprintf('Tb5=%.3f  Tb3=%.3f  Tb4=%.3f  Tb1=%.3f  Tb2=%.3f\n\n', Tb5, Tb3, Tb4, Tb1, Tb2);

fprintf('--- Wall model parameters ---\n');
fprintf('h_wall = %.2f W/m^2-K, Tamb_wall = %.2f C\n\n', h_wall, T_amb_wall);

fprintf('--- Notes ---\n');
fprintf('PCB-to-wall cooling is modeled as in-plane conduction to two side walls in parallel.\n');
fprintf('Adjust W_board, t_board, H_case, and k_inplane to match the real design.\n');
fprintf('To disable PCB-to-air convection and keep only wall cooling, set h_board_air = 0.\n');

%% ------------------------------------------------------------------------
% Local function: solve one zone
%
% Unknown vector:
%   x = [Tc1 Tc2 ... Tcn Tb]^T
%
% Component energy balance for each component i:
%   Qi = (Tci - Tair)/R_ca_i + (Tci - Tb)/R_cb_i
%
% Board energy balance:
%   Qpcb + sum_i (Tci - Tb)/R_cb_i = (Tb - Tair)/R_ba + (Tb - Tamb)/R_bw
%
% where:
%   R_ca_i = case-to-air resistance of component i
%   R_cb_i = case-to-board resistance of component i
%   R_ba   = board-to-internal-air resistance
%   R_bw   = board-to-wall resistance
%
% The board-to-wall resistance is modeled as:
%   board -> in-plane conduction -> side walls -> wall convection
%
% Two identical side-wall conduction paths are assumed in parallel.
%% ------------------------------------------------------------------------
function [Tc, Tb, info] = localSolveZone(Q_list, Rca_list, Rcb_list, Qpcb, Tair, y_zone, ...
                                         W_board, t_board, k_inplane, h_wall, H_case, ...
                                         h_board_air, Tamb_wall)

    n = length(Q_list);

    % PCB convection area to internal air:
    % top + bottom surfaces of the board in this zone
    A_board_air = 2 * (W_board * y_zone);

    if h_board_air > 0
        R_ba = 1/(h_board_air * A_board_air);
        G_ba = 1/R_ba;
    else
        R_ba = inf;
        G_ba = 0;
    end

    % PCB conduction path to the two side walls
    % Each side wall is at a distance W_board/2 from the centerline
    L_cond = W_board/2;
    A_cond = t_board * y_zone;

    R_cond_one = L_cond / (k_inplane * A_cond);
    R_cond_eq  = R_cond_one / 2;   % two identical paths in parallel

    % Convection area of the two side walls in this zone
    A_wall = 2 * (H_case * y_zone);
    R_conv_wall = 1/(h_wall * A_wall);

    % Total board-to-wall resistance
    R_bw = R_cond_eq + R_conv_wall;
    G_bw = 1/R_bw;

    % Linear system A*x = b
    % x = [Tc1 ... Tcn Tb]^T
    A = zeros(n+1, n+1);
    b = zeros(n+1, 1);

    % Component equations
    for i = 1:n
        G_ca = 1/Rca_list(i);
        G_cb = 1/Rcb_list(i);

        % Qi = G_ca*(Tci - Tair) + G_cb*(Tci - Tb)
        % Rearranged into matrix form:
        % (G_ca + G_cb)*Tci - G_cb*Tb = Qi + G_ca*Tair
        A(i,i)     = (G_ca + G_cb);
        A(i,n+1)   = -G_cb;
        b(i)       = Q_list(i) + G_ca*Tair;
    end

    % Board equation
    % Qpcb + sum_i G_cb*(Tci - Tb) = G_ba*(Tb - Tair) + G_bw*(Tb - Tamb_wall)
    sumGcb = sum(1./Rcb_list);

    for i = 1:n
        A(n+1,i) = (1/Rcb_list(i));
    end
    A(n+1,n+1) = -(sumGcb + G_ba + G_bw);
    b(n+1)     = -Qpcb - (G_ba*Tair + G_bw*Tamb_wall);

    % Solve for component temperatures and zone board temperature
    x = A\b;
    Tc = x(1:n);
    Tb = x(n+1);

    % Store useful intermediate quantities
    info = struct();
    info.R_ba = R_ba;
    info.R_bw = R_bw;
    info.R_cond_eq = R_cond_eq;
    info.R_conv_wall = R_conv_wall;
    info.A_board_air = A_board_air;
    info.A_wall = A_wall;
end