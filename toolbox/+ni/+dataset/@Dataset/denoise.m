function that = denoise (this, params)
	%DENOISE    Denoise a dataset
	%
	%  Y = DENOISE(X, 'params', VAL, 'params', VAL, ...) denoises an array
	%  of time-series dataset X and returns a denoised dataset array Y.
	%
	%  DENOISE(..., 'noise', NOISE) removes the effects of a set of
	%  covariates NOISE on X through linear regression. NOISE must have the
	%  same number of rows as X.
	%
	%  DENOISE(..., 'signal', SIGNAL) allows to specify an additional matrix
	%  COV of components which must *not* be removed from X. Use this option
	%  non-aggressive denoising (i.e., in order to preserve the variance
	%  shared between NOISE and SIGNAL).
	%
	%  DENOISE(..., 'detrend', ORDER) detrends data up to order ORDER. For
	%  example, an ORDER of 1 removes linear trends, an ORDER of 2 removes
	%  linear and quadratic trends, etc.
	%
	%  DENOISE(..., 'demean', true) also demeans the data, so that each
	%  column of the dataset has a mean of zero.
	%
	%  DENOISE(..., 'despike', 'before') despikes the data before
	%  regressing out covariates.
	%
	%  DENOISE(..., 'despike', 'after') despikes the data after
	%  regressing out covariates.
	%
	%  DENOISE(..., 'regions', ROIS) uses signal extracted from regions ROIS
	%  as additional noise regressors. The function uses extractRegionalData
	%  to extract the signal and accepts the following further options
	%  which are passed to extractRegionalData: 'summary', 'components',
	%  'pca', 'erosion', 'roiThreshold', 'maskZeros'. See the documentation
	%  for further details
	%
	%  DENOISE(..., 'lpf', LPF, 'hpf', HPF) allows to band-pass filter the
	%  data, with low-pass filter cutoff LPF and high-pass filter cutoff
	%  HPF, expressed in Hz.

	arguments
		this(1,:)					ni.dataset.Dataset
		params.noise(:,:)			double {mustBeReal, mustBeFinite} = []
		params.signal(:,:)			double {mustBeReal, mustBeFinite} = []
		params.despike(1,1)			string {mustBeMember(params.despike, ["none","before","after"])} = "none"
		params.detrend(1,1)			double {mustBeInteger, mustBeNonnegative} = 0
		params.regions
		params.summary(1,1)			string {mustBeMember(params.summary, ["mean","eigen","wtmean","wteigen","median"])} = "mean"
		params.components(1,1)		double {mustBeInteger, mustBePositive} = 1
		params.pca(1,1)				logical = true
		params.erosion(1,1)			double {mustBeInteger, mustBeNonnegative} = 0
		params.roiThreshold(1,1)	double {mustBeReal, mustBeFinite} = 0
		params.maskZeros(1,1)		logical = false
		params.lpf(1,1)				double {mustBeReal, mustBePositive} = Inf
		params.hpf(1,1)				double {mustBeReal, mustBeFinite, mustBeNonnegative} = 0
		params.demean(1,1)			logical = false
	end

	% Load datasets, check if time series
	if ~all(isTimeSeries(this))
		error('These datasets do not contain a time series.');
	end

	% Check number of regressors
	n = cat(1, this.dim);
	n = [0; cumsum(n(:,1))];
	if isempty(params.noise)
		params.noise = zeros(n(end), 0);
	else
		assert(size(params.noise,1) == n(end), 'Number of rows in the noise matrix must be the same as the number of rows in the data.');
	end
	if isempty(params.signal)
		params.signal = zeros(n(end), 0);
	else
		assert(size(params.signal,1) == n(end), 'Number of rows in the signal matrix must be the same as the number of rows in the data.');
	end

	% Demean regressors
	params.noise = params.noise - mean(params.noise, 1);
	params.signal = params.signal - mean(params.signal, 1);

	% Proceed to denoise one dataset at a time
	that = ni.dataset.Dataset.empty;
	for i=1:length(this)
		dat = single(denoise_dataset(this(i), value(this(i).data), n(i)+1, n(i+1), params));
		that(i) = ni.dataset.Dataset(this(i).rows, this(i).space, dat);
		that(i).mask = this(i).mask;
	end
end

function dat = denoise_dataset (D, dat, from, to, params)
	% Despike
	if params.despike == "before"
		dat = despike(dat);
	end

	% Assemble regressors
	X = [detrend_covariates(size(dat,1), params.detrend), params.noise(from:to,:)];

	% Extract region data
	if isfield(params, 'regions')
		roi = extractRegionalData(D, params.regions, ...
			'summary',		params.summary, ...
			'components',	params.components, ...
			'pca',			params.pca, ...
			'covariates',	X, ...
			'erosion',		params.erosion, ...
			'roiThreshold', params.roiThreshold, ...
			'maskZeros',	params.maskZeros);
		roi = [roi{:}];
		X = [X, roi - mean(roi,1)];
	end

	% Add constant term and signal covariates
	X = [ones(size(dat,1),1), X];
	ncomp = size(X,2);
	X = [X, params.signal(from:to,:)];

	% Invert design matrix and compute betas
	try
		iX = pinv(X);
	catch
		iX = pinv(X'*X)*X';
	end
	beta = iX * dat;

	% Remove the effect of covariates
	dat = dat - X(:,1:ncomp) * beta(1:ncomp,:);

	% Despike
	if params.despike == "after"
		dat = despike(dat);
	end

	% Band-pass filter
	if isfinite(params.lpf) || params.hpf > 0
		dat = band_pass_filter(dat, D.rows.step, params.lpf, params.hpf);
	end

	% Re-add average
	if ~params.demean
		dat = dat + beta(1,:);
	end
end

function y = detrend_covariates (n, degree)
	if degree == 0
		y = zeros(n, 0);
	else
		y = linspace(-1, 1, n)' .^ (1:degree);
	end
end

function y = despike (x)
	m = median(x, 1);
	s = 4 * median(abs(x - m));
	y  = m + s .* tanh((x - m) ./ max(eps, s));
end

function y = band_pass_filter (x, rt, lpf, hpf)
	Nx	= size(x,1);
	fy	= fft(cat(1,x,flipud(x)), [], 1);
	f	= (0:size(fy,1)-1);
	f	= min(f,size(fy,1)-f);
	idx = f < hpf * (rt * size(fy,1)) | f >= lpf * (rt * size(fy,1));
	fy(idx,:) = 0;
	y	= real(ifft(fy, [], 1));
	y	= y(1:Nx,:);
end
