function gen_stim(outdir)
%GEN_STIM Write the FIR test stimulus (coefficient writes and samples) to
%   outdir/stim.txt for tb/tb_fir_matlab.sv, and the matching case list to
%   outdir/cases.mat for check_rtl.m. Fixed seed, so runs are repeatable.
    if nargin < 1, outdir = '.'; end
    rng(4823);
    taps = 64;
    cases = struct('name', {}, 'coeffs', {}, 'x', {}, 'ideal', {});

    % 1. Low-pass: windowed-sinc (Hamming), cutoff 0.2*Nyquist, quantized to
    %    Q1.15 with round-to-nearest. Input: two tones, one in and one out of band.
    n = (0:taps-1)' - (taps-1)/2;
    fc = 0.1;                                   % cycles/sample (0.2*Nyquist)
    hd = 2*fc*sinc_(2*fc*n) .* (0.54 - 0.46*cos(2*pi*(0:taps-1)'/(taps-1)));
    k = (0:2047)';
    xd = 0.45*sin(2*pi*0.03*k) + 0.45*sin(2*pi*0.35*k);
    cases(end+1) = mkcase('lowpass_two_tone', q15(hd), q15(xd), struct('h', hd, 'x', xd));

    % 2. Random full-scale coefficients and samples: the accumulator wraps.
    cases(end+1) = mkcase('random_full_scale', ...
        int16(randi([-32768 32767], taps, 1)), int16(randi([-32768 32767], 1024, 1)), []);

    % 3. Corners: -1.0 coefficients against -1.0/+max samples (largest products,
    %    acc overflow), then alternating signs.
    xc = int16(repmat([-32768; -32768; 32767; 0; 1; -1], 64, 1));
    cases(end+1) = mkcase('corner_min_max', int16(-32768*ones(taps, 1)), xc, []);
    calt = int16(32767*(-1).^(0:taps-1)');
    cases(end+1) = mkcase('alternating_sign', calt, int16(32767*(-1).^(0:255)'), []);

    % 4. The lab testbench's triangular taps and a 0.5 impulse.
    tri = int16(128*min((1:taps)', (taps:-1:1)'));
    ximp = zeros(128, 1, 'int16'); ximp(1) = int16(16384);
    cases(end+1) = mkcase('impulse_triangular', tri, ximp, []);

    % stim.txt: "P <hex>" = priming sample (output not checked; the RTL does
    % not reset its sample buffer), "C <addr> <hex>" = coefficient write,
    % "S <hex>" = checked sample.
    fid = fopen(fullfile(outdir, 'stim.txt'), 'w');
    for i = 1:taps, fprintf(fid, 'P 0000\n'); end
    for c = 1:numel(cases)
        for a = 0:taps-1
            fprintf(fid, 'C %02x %04x\n', a, u16(cases(c).coeffs(a+1)));
        end
        for s = 1:numel(cases(c).x)
            fprintf(fid, 'S %04x\n', u16(cases(c).x(s)));
        end
    end
    fclose(fid);
    save(fullfile(outdir, 'cases.mat'), 'cases');
    fprintf('gen_stim: %d cases, %d checked samples\n', numel(cases), ...
        sum(arrayfun(@(s) numel(s.x), cases)));
end

function s = mkcase(name, coeffs, x, ideal)
    s = struct('name', name, 'coeffs', int16(coeffs(:)), 'x', int16(x(:)), 'ideal', ideal);
end

function q = q15(v)
    q = int16(max(min(round(v*32768), 32767), -32768));   % round, saturate
end

function u = u16(v)
    u = double(typecast(int16(v), 'uint16'));
end

function y = sinc_(t)
    y = ones(size(t)); nz = t ~= 0;
    y(nz) = sin(pi*t(nz))./(pi*t(nz));
end
