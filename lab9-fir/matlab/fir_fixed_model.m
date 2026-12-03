function y = fir_fixed_model(coeffs, x, hist)
%FIR_FIXED_MODEL Bit-accurate model of rtl/fir_core.v (64-tap FIR).
%   y = fir_fixed_model(coeffs, x, hist) filters the int16 samples x with
%   the int16 coefficients coeffs (Q1.15) and returns the int16 outputs y
%   (Q1.15) the RTL produces:
%     - 16x16 signed products (Q2.30, exact in 32 bits)
%     - a 32-bit accumulator that wraps on overflow (no saturation)
%     - output = acc[30:15], i.e. truncation toward -inf with wrap
%   hist (optional) is the 64-sample history before x(1), newest first.
%   Integer arithmetic only, so no toolbox is needed.

    taps = numel(coeffs);
    c = int64(coeffs(:));
    if nargin < 3, hist = zeros(taps, 1); end
    h = int64(hist(:));
    two32 = int64(2)^32;
    y = zeros(numel(x), 1, 'int16');
    for n = 1:numel(x)
        h = [int64(x(n)); h(1:end-1)];          % newest sample first
        acc = mod(sum(c .* h), two32);          % 32-bit wrapping accumulator
        out = mod(idivide(acc, int64(2)^15, 'floor'), int64(2)^16);  % acc[30:15]
        if out >= 2^15, out = out - 2^16; end
        y(n) = int16(out);
    end
end
