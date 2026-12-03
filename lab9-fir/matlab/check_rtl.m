function ok = check_rtl(outdir)
%CHECK_RTL Compare the RTL outputs (outdir/rtl_out.txt from
%   tb/tb_fir_matlab.sv) with fir_fixed_model.m, bit for bit, case by case.
%   For the low-pass case also report the fixed-point error against a
%   double-precision filter of the unquantized taps and input.
    if nargin < 1, outdir = '.'; end
    S = load(fullfile(outdir, 'cases.mat')); cases = S.cases;
    fid = fopen(fullfile(outdir, 'rtl_out.txt')); raw = textscan(fid, '%s'); fclose(fid);
    rtl = typecast(uint16(hex2dec(raw{1})), 'int16');

    hist = zeros(64, 1);                         % primed with 64 zeros
    pos = 0; ok = true; total = 0;
    for c = 1:numel(cases)
        cs = cases(c); n = numel(cs.x);
        if pos + n > numel(rtl)
            error('check_rtl: rtl_out.txt has %d outputs, expected more', numel(rtl));
        end
        ref = fir_fixed_model(cs.coeffs, cs.x, hist);
        got = rtl(pos+1:pos+n);
        bad = find(got ~= ref);
        fprintf('%-20s %5d outputs  %5d mismatches\n', cs.name, n, numel(bad));
        if ~isempty(bad)
            ok = false;
            for b = bad(1:min(5, end))'
                fprintf('   idx %d: rtl %d model %d\n', b, got(b), ref(b));
            end
        end
        if ~isempty(cs.ideal)
            yd = filter(cs.ideal.h, 1, cs.ideal.x);          % double precision
            e = double(got)/32768 - yd;
            fprintf('   vs double precision: max |err| %.3g (%.1f LSB), SQNR %.1f dB\n', ...
                max(abs(e)), max(abs(e))*32768, 10*log10(sum(yd.^2)/sum(e.^2)));
        end
        h = [flipud(double(cs.x(max(1, n-63):n))); hist];   % carry history
        hist = h(1:64);
        pos = pos + n; total = total + n;
    end
    if pos ~= numel(rtl)
        ok = false; fprintf('extra RTL outputs: %d\n', numel(rtl) - pos);
    end
    if ok
        fprintf('MATLAB CHECK PASS: %d outputs bit-exact\n', total);
    else
        fprintf('MATLAB CHECK FAIL\n');
    end
end
